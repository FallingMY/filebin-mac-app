import AppKit
import SwiftUI

struct HistoryView: View {
    var historyStore: HistoryStore
    var onSwitchToDownload: ((String) -> Void)?

    @State private var searchText: String = ""
    @State private var selectedItems: Set<UUID> = []
    @State private var expandedItem: UUID?
    @State private var showingDeleteConfirmation = false
    @State private var deleteError: String?
    @State private var isDeleting = false

    private var filteredItems: [HistoryStore.HistoryRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return historyStore.records }
        return historyStore.records.filter { item in
            item.binId.lowercased().contains(query)
                || item.title.lowercased().contains(query)
                || item.files.contains { $0.name.lowercased().contains(query) }
        }
    }

    private var allFilteredSelected: Bool {
        !filteredItems.isEmpty && filteredItems.allSatisfy { selectedItems.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
                .padding(12)

            Divider()

            if historyStore.records.isEmpty {
                emptyState
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(filteredItems) { item in
                            historyRow(item)
                                .transition(.asymmetric(
                                    insertion: .opacity,
                                    removal: .opacity.combined(with: .move(edge: .trailing))
                                ))
                        }
                    }
                    .padding(12)
                }
            }

            if !selectedItems.isEmpty {
                Divider()
                batchActionBar
                    .padding(12)
            }
        }
        .confirmationDialog("删除选中项目？", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
            Button("删除选中", role: .destructive) {
                deleteSelectedItems()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text(selectedItemNames.joined(separator: "、"))
        }
        .alert("删除失败", isPresented: .init(
            get: { deleteError != nil },
            set: { if !$0 { deleteError = nil } }
        )) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(deleteError ?? "")
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            Image(systemName: "clock")
                .font(.system(size: 40))
                .foregroundColor(.secondary.opacity(0.5))
            Text("暂无上传记录")
                .font(.headline)
                .foregroundColor(.secondary)
            Text("上传文件后，记录会出现在这里")
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("搜索 bin ID 或文件名", text: $searchText)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))

            Toggle("全选", isOn: Binding(
                get: { allFilteredSelected },
                set: { isSelected in
                    if isSelected {
                        selectedItems.formUnion(filteredItems.map(\.id))
                    } else {
                        selectedItems.subtract(filteredItems.map(\.id))
                    }
                }
            ))
            .toggleStyle(.checkbox)
        }
    }

    // MARK: - Row
    private func historyRow(_ item: HistoryStore.HistoryRecord) -> some View {
        VStack(spacing: 0) {
            ZStack(alignment: .leading) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            expandedItem = expandedItem == item.id ? nil : item.id
                        }
                    }

                HStack(spacing: 10) {
                    Toggle("", isOn: Binding(
                        get: { selectedItems.contains(item.id) },
                        set: { isSelected in
                            if isSelected {
                                selectedItems.insert(item.id)
                            } else {
                                selectedItems.remove(item.id)
                            }
                        }
                    ))
                    .toggleStyle(.checkbox)
                    .labelsHidden()
                    .onTapGesture { }
                    .padding(.vertical, 4)

                    Image(systemName: item.icon)
                        .frame(width: 22)
                        .foregroundStyle(item.expiryStatus.isExpired ? Color.secondary : Color.accentColor)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.fileCount > 1 ? "\(item.title) + \(item.fileCount - 1)" : item.title)
                            .font(.callout.weight(.medium))
                            .lineLimit(1)
                        Text("\(item.binId) · \(item.totalSize) · \(item.timeAgo)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    statusBadge(item.expiryStatus)

                    Image(systemName: expandedItem == item.id ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(12)
            }
            .fixedSize(horizontal: false, vertical: true)

            if expandedItem == item.id {
                expandedDetails(item)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 12)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .background(
            Color(nsColor: .controlBackgroundColor)
                .opacity(item.expiryStatus.isExpired ? 0.48 : 1),
            in: RoundedRectangle(cornerRadius: 12)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(selectedItems.contains(item.id) ? Color.accentColor : Color.clear, lineWidth: 1.5)
        )
        .opacity(item.expiryStatus.isExpired ? 0.65 : 1)
    }

    // MARK: - Expanded Details
    private func expandedDetails(_ item: HistoryStore.HistoryRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 6) {
                GridRow {
                    Text("Bin ID:").foregroundStyle(.secondary)
                    Text(item.binId)
                }
                GridRow {
                    Text("创建:").foregroundStyle(.secondary)
                    Text(item.createdAt.formatted(date: .abbreviated, time: .shortened))
                }
                GridRow {
                    Text("到期:").foregroundStyle(.secondary)
                    Text(item.expiresAtText)
                }
                GridRow {
                    Text("文件数:").foregroundStyle(.secondary)
                    Text("\(item.fileCount)")
                }
            }
            .font(.caption)

            // 文件列表（仅展示，无下载按钮）
            VStack(spacing: 6) {
                Text("文件列表")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.secondary)
                ForEach(item.files) { file in
                    HStack(spacing: 8) {
                        Image(systemName: file.icon)
                            .frame(width: 22)
                        Text(file.name)
                            .lineLimit(1)
                        Spacer()
                        Text(file.size)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)
                    .padding(.vertical, 2)
                }
            }
            .padding(.vertical, 4)

            // 操作按钮
            HStack(spacing: 8) {
                Button("跳转到下载页解析") {
                    onSwitchToDownload?(item.binId)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button("复制链接") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("https://filebin.net/\(item.binId)", forType: .string)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Button("浏览器打开") {
                    if let url = URL(string: "https://filebin.net/\(item.binId)") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                Spacer()

                Button("删除", role: .destructive) {
                    deleteSingleItem(item)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isDeleting)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [5]))
                .foregroundStyle(.secondary.opacity(0.35))
        )
    }

    // MARK: - Status Badge
    private func statusBadge(_ status: HistoryStore.HistoryRecord.ExpiryStatus) -> some View {
        Text(titleForStatus(status))
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(colorForStatus(status).opacity(0.16), in: Capsule())
            .foregroundStyle(colorForStatus(status))
    }

    private func titleForStatus(_ status: HistoryStore.HistoryRecord.ExpiryStatus) -> String {
        switch status {
        case .active: return "有效"
        case .expiring: return "即将过期"
        case .expired: return "已过期"
        }
    }

    private func colorForStatus(_ status: HistoryStore.HistoryRecord.ExpiryStatus) -> Color {
        switch status {
        case .active: return .green
        case .expiring: return .yellow
        case .expired: return .gray
        }
    }

    // MARK: - Batch
    private var batchActionBar: some View {
        HStack {
            Text("已选择 \(selectedItems.count) 项")
                .font(.callout.weight(.medium))
            Spacer()
            Button("取消") { selectedItems.removeAll() }
            Button("删除选中", role: .destructive) {
                showingDeleteConfirmation = true
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(isDeleting)
        }
    }

    private var selectedItemNames: [String] {
        historyStore.records.filter { selectedItems.contains($0.id) }.map(\.title)
    }

    // MARK: - Delete Logic (API-first)

    private func deleteSingleItem(_ item: HistoryStore.HistoryRecord) {
        isDeleting = true
        let api = FilebinAPI()

        Task { @MainActor in
            do {
                try await api.deleteBin(item.binId)
                withAnimation(.easeInOut(duration: 0.25)) {
                    historyStore.deleteRecord(id: item.id)
                    selectedItems.remove(item.id)
                    expandedItem = nil
                }
            } catch {
                deleteError = "线上删除失败: \(error.localizedDescription)\n记录已保留。"
            }
            isDeleting = false
        }
    }

    private func deleteSelectedItems() {
        isDeleting = true
        let idsToDelete = selectedItems
        let records = historyStore.records.filter { idsToDelete.contains($0.id) }
        let api = FilebinAPI()
        var failedIDs: Set<UUID> = []
        var failedNames: [String] = []

        Task { @MainActor in
            for record in records {
                do {
                    try await api.deleteBin(record.binId)
                } catch {
                    failedIDs.insert(record.id)
                    failedNames.append(record.title)
                }
            }

            let successIDs = idsToDelete.subtracting(failedIDs)
            if !successIDs.isEmpty {
                withAnimation(.easeInOut(duration: 0.25)) {
                    historyStore.deleteRecords(ids: successIDs)
                }
            }
            selectedItems.removeAll()
            expandedItem = nil

            if !failedNames.isEmpty {
                deleteError = "以下 bin 线上删除失败，已保留记录:\n\(failedNames.joined(separator: "、"))"
            }

            isDeleting = false
        }
    }
}
