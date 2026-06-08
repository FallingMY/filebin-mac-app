import Foundation

actor UploadEngine {
    private let api = FilebinAPI()
    private var queue: [UploadTask] = []
    private var activeCount = 0
    private let maxConcurrent: Int
    private let maxRetries: Int
    private var continuations: [UUID: AsyncStream<UploadTask>.Continuation] = [:]

    init(maxConcurrent: Int = 2, maxRetries: Int = 3) {
        self.maxConcurrent = maxConcurrent
        self.maxRetries = maxRetries
    }

    struct UploadTask: Identifiable, Sendable {
        let id: UUID
        let fileURL: URL
        let filename: String
        let data: Data
        var retryCount: Int
        var status: TaskStatus
    }

    enum TaskStatus: Sendable {
        case queued
        case uploading(progress: Double)
        case completed(binId: String, binUrl: URL)
        case failed(error: String)
    }

    func enqueue(fileURL: URL) async {
        do {
            let data = try Data(contentsOf: fileURL)
            let task = UploadTask(
                id: UUID(),
                fileURL: fileURL,
                filename: fileURL.lastPathComponent,
                data: data,
                retryCount: 0,
                status: .queued
            )
            queue.append(task)
            notify(task)
            drainQueue()
        } catch {
            let task = UploadTask(
                id: UUID(),
                fileURL: fileURL,
                filename: fileURL.lastPathComponent,
                data: Data(),
                retryCount: 0,
                status: .failed(error: error.localizedDescription)
            )
            notify(task)
        }
    }

    func enqueue(files: [URL]) async {
        for fileURL in files {
            await enqueue(fileURL: fileURL)
        }
    }

    func cancel(taskId: UUID) async {
        guard let index = queue.firstIndex(where: { $0.id == taskId }) else { return }
        var task = queue.remove(at: index)
        task.status = .failed(error: "Cancelled")
        notify(task)
        continuations[taskId]?.finish()
        continuations[taskId] = nil
    }

    func cancelAll() async {
        let tasks = queue
        queue.removeAll()
        for var task in tasks {
            task.status = .failed(error: "Cancelled")
            notify(task)
            continuations[task.id]?.finish()
            continuations[task.id] = nil
        }
    }

    func progressStream(for taskId: UUID) -> AsyncStream<UploadTask> {
        let (stream, continuation) = AsyncStream.makeStream(of: UploadTask.self)
        continuations[taskId] = continuation
        return stream
    }

    private func drainQueue() {
        while activeCount < maxConcurrent, !queue.isEmpty {
            var task = queue.removeFirst()
            activeCount += 1
            task.status = .uploading(progress: 0)
            notify(task)

            Task {
                await process(task)
            }
        }
    }

    private func process(_ task: UploadTask) async {
        var currentTask = task

        do {
            currentTask.status = .uploading(progress: 1)
            notify(currentTask)
            let result = try await api.upload(data: currentTask.data, filename: currentTask.filename)
            currentTask.status = .completed(
                binId: result.binId,
                binUrl: FilebinAPI.baseURL.appending(path: result.binId)
            )
            notify(currentTask)
            finish(currentTask)
        } catch {
            if currentTask.retryCount < maxRetries {
                currentTask.retryCount += 1
                currentTask.status = .queued
                queue.append(currentTask)
                notify(currentTask)
            } else {
                currentTask.status = .failed(error: error.localizedDescription)
                notify(currentTask)
                finish(currentTask)
            }
        }

        activeCount -= 1
        drainQueue()
    }

    private func notify(_ task: UploadTask) {
        continuations[task.id]?.yield(task)
    }

    private func finish(_ task: UploadTask) {
        continuations[task.id]?.finish()
        continuations[task.id] = nil
    }
}
