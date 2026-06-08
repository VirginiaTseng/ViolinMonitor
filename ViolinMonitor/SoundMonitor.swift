import Foundation
import AVFoundation
import SoundAnalysis

/// 里程碑 1 的核心：麦克风 → SoundAnalysis 自带分类器 → 实时小提琴置信度。
///
/// 设计要点：
/// - 用系统自带分类器 `.version1`，标签 `violin_fiddle`，零模型文件、零依赖。
/// - SNAudioStreamAnalyzer 自动处理窗口/重采样；我们只负责把麦克风 PCM 喂进去。
/// - 音频 tap 回调在实时线程，分析放到单独串行队列，避免卡音频线程。
@MainActor
final class SoundMonitor: ObservableObject {

    // 盯的目标标签（已用 macOS 验证存在于 version1 分类器中）
    static let violinLabel = "violin_fiddle"

    // —— 发布给 UI 的状态 ——
    @Published var isRunning = false
    @Published var violinConfidence: Double = 0      // 0...1，小提琴这一类的实时置信度
    @Published var isViolinDetected = false          // 经迟滞平滑后的判定
    @Published var topLabel: String = "—"            // 当前最响的那一类（调试用）
    @Published var topConfidence: Double = 0
    @Published var statusText: String = "未启动"
    @Published var micDenied = false

    // —— 迟滞参数（先给经验值，里程碑 2 再细调）——
    private let enterThreshold = 0.40   // 高于它才算"进入小提琴"
    private let exitThreshold  = 0.25   // 低于它才算"退出"，中间区维持原状态，避免抖动

    // —— 音频/分析对象 ——
    private let audioEngine = AVAudioEngine()
    private var streamAnalyzer: SNAudioStreamAnalyzer?
    private var observer: ClassificationObserver?
    private let analysisQueue = DispatchQueue(label: "com.violinmonitor.analysis")
    private var framePosition: AVAudioFramePosition = 0

    // MARK: - 启停

    func toggle() {
        isRunning ? stop() : start()
    }

    func start() {
        guard !isRunning else { return }
        requestMicPermission { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.micDenied = true
                self.statusText = "麦克风权限被拒绝"
                return
            }
            self.micDenied = false
            do {
                try self.startEngine()
                self.isRunning = true
                self.statusText = "监测中…"
            } catch {
                self.statusText = "启动失败：\(error.localizedDescription)"
            }
        }
    }

    func stop() {
        guard isRunning else { return }
        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
        streamAnalyzer?.completeAnalysis()
        streamAnalyzer = nil
        observer = nil
        framePosition = 0
        isRunning = false
        violinConfidence = 0
        isViolinDetected = false
        topLabel = "—"
        topConfidence = 0
        statusText = "已停止"
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // MARK: - 引擎搭建

    private func startEngine() throws {
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: [])
        try session.setActive(true, options: .notifyOthersOnDeactivation)

        let inputNode = audioEngine.inputNode
        let format = inputNode.outputFormat(forBus: 0)

        // 分析器按麦克风的原生格式建；框架内部会自己处理到模型所需的采样率
        let analyzer = SNAudioStreamAnalyzer(format: format)
        let request = try SNClassifySoundRequest(classifierIdentifier: .version1)
        // 想让判定更灵敏/更稳，可调 windowDuration（这里用默认）
        let obs = ClassificationObserver { [weak self] label, confidence, top, topConf in
            // 回到主线程更新 UI
            Task { @MainActor in
                self?.handleResult(violin: confidence, top: top, topConf: topConf)
            }
        }
        try analyzer.add(request, withObserver: obs)

        self.streamAnalyzer = analyzer
        self.observer = obs

        inputNode.installTap(onBus: 0, bufferSize: 8192, format: format) { [weak self] buffer, _ in
            guard let self else { return }
            let pos = self.framePosition
            self.framePosition += AVAudioFramePosition(buffer.frameLength)
            self.analysisQueue.async {
                analyzer.analyze(buffer, atAudioFramePosition: pos)
            }
        }

        audioEngine.prepare()
        try audioEngine.start()
    }

    // MARK: - 结果处理（迟滞平滑）

    private func handleResult(violin: Double, top: String, topConf: Double) {
        violinConfidence = violin
        topLabel = top
        topConfidence = topConf

        if isViolinDetected {
            if violin < exitThreshold { isViolinDetected = false }
        } else {
            if violin > enterThreshold { isViolinDetected = true }
        }
    }

    // MARK: - 权限

    private func requestMicPermission(_ completion: @escaping (Bool) -> Void) {
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        }
    }
}

/// SNResultsObserving 实现：从每帧分类结果里抠出 violin_fiddle 的置信度 + 最响的类。
private final class ClassificationObserver: NSObject, SNResultsObserving {
    let onResult: (_ label: String, _ violinConfidence: Double, _ topLabel: String, _ topConfidence: Double) -> Void

    init(onResult: @escaping (String, Double, String, Double) -> Void) {
        self.onResult = onResult
    }

    func request(_ request: SNRequest, didProduce result: SNResult) {
        guard let result = result as? SNClassificationResult else { return }

        let violin = result.classification(forIdentifier: SoundMonitor.violinLabel)?.confidence ?? 0
        let top = result.classifications.first
        onResult(SoundMonitor.violinLabel,
                 violin,
                 top?.identifier ?? "—",
                 top?.confidence ?? 0)
    }

    func request(_ request: SNRequest, didFailWithError error: Error) {
        print("SoundAnalysis 失败：\(error)")
    }

    func requestDidComplete(_ request: SNRequest) { }
}
