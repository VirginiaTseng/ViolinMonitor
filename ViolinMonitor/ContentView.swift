import SwiftUI

struct ContentView: View {
    @StateObject private var monitor = SoundMonitor()

    var body: some View {
        VStack(spacing: 28) {
            Text("小提琴监测")
                .font(.largeTitle.bold())

            // 大圆指示器：检测到小提琴时变绿放大
            ZStack {
                Circle()
                    .fill(monitor.isViolinDetected ? Color.green.opacity(0.25) : Color.gray.opacity(0.15))
                    .frame(width: 220, height: 220)
                Circle()
                    .stroke(monitor.isViolinDetected ? Color.green : Color.gray, lineWidth: 6)
                    .frame(width: 220, height: 220)
                VStack(spacing: 6) {
                    Image(systemName: monitor.isViolinDetected ? "music.note" : "waveform")
                        .font(.system(size: 56))
                        .foregroundStyle(monitor.isViolinDetected ? .green : .secondary)
                    Text(monitor.isViolinDetected ? "听到小提琴" : "未检测到")
                        .font(.headline)
                        .foregroundStyle(monitor.isViolinDetected ? .green : .secondary)
                }
            }
            .scaleEffect(monitor.isViolinDetected ? 1.05 : 1.0)
            .animation(.easeInOut(duration: 0.2), value: monitor.isViolinDetected)

            // 小提琴置信度条
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("小提琴置信度")
                    Spacer()
                    Text(String(format: "%.0f%%", monitor.violinConfidence * 100))
                        .monospacedDigit()
                        .bold()
                }
                .font(.subheadline)
                ProgressView(value: monitor.violinConfidence)
                    .tint(.green)
            }
            .padding(.horizontal)

            // 调试：当前最响的类别
            VStack(spacing: 2) {
                Text("当前最响：\(monitor.topLabel)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(String(format: "%.0f%%", monitor.topConfidence * 100))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text(monitor.statusText)
                .font(.footnote)
                .foregroundStyle(monitor.micDenied ? .red : .secondary)

            Button(action: { monitor.toggle() }) {
                Text(monitor.isRunning ? "停止监测" : "开始监测")
                    .font(.title3.bold())
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(monitor.isRunning ? Color.red : Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal)
        }
        .padding(.vertical, 40)
    }
}

#Preview {
    ContentView()
}
