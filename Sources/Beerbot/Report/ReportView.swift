import BeerbotCore
import SwiftUI

/// The second page of the bill: how a week went.
struct ReportView: View {
    let state: ListState
    let report: WeekReport

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 2) {
                Button { withAnimation(.snappy) { state.closeReport() } } label: {
                    Label(Copy.week, systemImage: "chevron.left").frame(height: 32).contentShape(.rect)
                }
                Spacer()
                arrow("arrowtriangle.left.fill", Copy.weekBefore, -1)
                Text(ReportText.range(report)).font(Paper.type(14, bold: true)).accessibilityLabel(Copy.week(ReportText.range(report)))
                arrow("arrowtriangle.right.fill", Copy.weekAfter, 1)
            }
            .buttonStyle(.plain)
            .font(Paper.type(14))
            Text("\u{201C}\(state.verdict)\u{201D}")
                .font(Paper.type(14)).foregroundStyle(Paper.red)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            if report.total > 0 {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(Copy.count(report.finished.count, report.total)).font(Paper.type(28, bold: true)).contentTransition(.numericText())
                    Text(Copy.finished).font(Paper.type(13)).foregroundStyle(Paper.quiet)
                }
                .padding(.top, 14)
                .padding(.bottom, 10)
                .accessibilityElement(children: .combine)
            }
            Perforation(opacity: 0.5).padding(.top, report.total > 0 ? 0 : 12)
            ForEach(ReportText.rows(report)) { row in
                line(row.name, row.value).padding(.vertical, 8).overlay(alignment: .bottom) { Perforation() }
            }
            if !report.oftenMoved.isEmpty {
                Text(Copy.oftenMoved).font(Paper.type(12, bold: true)).foregroundStyle(Paper.quiet).padding(.top, 12)
                ForEach(report.oftenMoved, id: \.taskID) { entry in
                    line(entry.title, Copy.times(entry.moves)).padding(.top, 6)
                }
            }
            if state.failed { Text(Copy.couldNotCopy).font(Paper.type(12.5)).foregroundStyle(Paper.red).padding(.top, 10) }
            Button(state.hasCopied ? Copy.copied : Copy.copyForWork) { state.copyReport() }
                .buttonStyle(BillButton(isMain: true))
                .disabled(report.total == 0)
                .opacity(report.total == 0 ? 0.4 : 1)
                .padding(.top, 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func line(_ name: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(name).font(Paper.type(14.5)).lineLimit(1)
            Spacer(minLength: 0)
            Text(value).font(Paper.type(14)).foregroundStyle(Paper.quiet).fixedSize()
        }
        .padding(.horizontal, 6)
        .accessibilityElement(children: .combine)
    }

    private func arrow(_ symbol: String, _ name: String, _ step: Int) -> some View {
        Button { withAnimation(.snappy) { state.stepReport(step) } } label: {
            Image(systemName: symbol).font(.system(size: 10)).frame(width: 30, height: 32).contentShape(.rect)
        }
        .disabled(!state.canStepReport(step))
        .opacity(state.canStepReport(step) ? 1 : 0.25)
        .accessibilityLabel(name)
    }
}
