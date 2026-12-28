import SwiftUI
import PDFKit
import Vision
import UniformTypeIdentifiers
import AppKit

private enum SmartPrintMode: String, CaseIterable, Identifiable {
    case smart = "Smart Print"
    case allColour = "All Colour"
    case allBlackAndWhite = "All Black & White"
    case colourPagesOnly = "Colour Pages Only"
    case blackAndWhitePagesOnly = "Black & White Pages Only"
    case selectedPages = "Selected Pages"

    var id: String { rawValue }
}

private struct PrintGroup: Identifiable {
    let id: Int
    let pageNumbers: [Int]
    let grayscale: Bool

    var modeName: String {
        grayscale ? "B&W" : "Colour"
    }

    var pageRange: String {
        guard let first = pageNumbers.first,
              let last = pageNumbers.last else {
            return ""
        }

        return first == last ? "\(first)" : "\(first)-\(last)"
    }
}

private struct SmartPrintQueueJob: Identifiable {
    let id: Int
    let printer: String
    let title: String
    let state: Int

    var status: String {
        switch state {
        case 3: return "Waiting"
        case 4: return "Paused"
        case 5: return "Printing"
        case 6: return "Stopped"
        default: return "Active"
        }
    }
}

struct ContentView: View {

    @State private var document: PDFDocument?
    @State private var pageResults: [PageColourResult] = []
    @State private var thumbnails: [Int: NSImage] = [:]
    @State private var overrides: [Int: PageColourType] = [:]
    @State private var recognizedText: [Int: String] = [:]

    @State private var showImporter = false
    @State private var documentName = ""
    @State private var statusMessage = "Open a PDF to begin."

    @State private var selectedPrintMode: SmartPrintMode = .smart
    @State private var selectedPageNumbers = ""
    @State private var previewGroups: [PrintGroup] = []
    @State private var showPrintPreview = false

    @State private var showPrintQueue = false
    @State private var printQueueJobs: [SmartPrintQueueJob] = []
    @State private var queueStatus = ""
    @State private var isRefreshingQueue = false
    @State private var queueToken = UUID().uuidString

    private var totalPages: Int {
        pageResults.count
    }

    private func effectiveType(for result: PageColourResult) -> PageColourType {
        overrides[result.pageNumber] ?? result.type
    }

    private var colourCount: Int {
        pageResults.filter {
            effectiveType(for: $0) == .colour
        }.count
    }

    private var blackAndWhiteCount: Int {
        pageResults.filter {
            effectiveType(for: $0) == .blackAndWhite
        }.count
    }

    private var reviewCount: Int {
        pageResults.filter {
            effectiveType(for: $0) == .review
        }.count
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            if document == nil {
                emptyState
            } else {
                analysisContent
            }

            Spacer(minLength: 0)

            HStack {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .frame(minWidth: 850, minHeight: 650)
        .background(Color(NSColor.windowBackgroundColor))
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                if let url = urls.first {
                    loadPDF(from: url)
                }

            case .failure(let error):
                statusMessage =
                    "Unable to open PDF: \(error.localizedDescription)"
            }
        }
        .sheet(isPresented: $showPrintPreview) {
            printPreview
        }
        .sheet(isPresented: $showPrintQueue) {
            printQueueView
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Image("SmartPrintLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 3) {
                Text("SmartPrintAI")
                    .font(.title2)
                    .fontWeight(.bold)

                Text("Intelligent PDF Printing")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button {
                showPrintQueue = true
                refreshPrintQueue()
            } label: {
                Label("Print Queue", systemImage: "printer")
            }

            Button {
                showImporter = true
            } label: {
                Label("Open PDF", systemImage: "doc.badge.plus")
            }
            .buttonStyle(.borderedProminent)
        }
        .padding()
    }

    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 65))
                .foregroundStyle(.blue)

            Text("Welcome to SmartPrintAI")
                .font(.title2)
                .fontWeight(.semibold)

            Text(
                "Open a PDF to identify pages suitable for colour or black-and-white printing."
            )
            .multilineTextAlignment(.center)
            .foregroundStyle(.secondary)
            .frame(maxWidth: 430)

            Button {
                showImporter = true
            } label: {
                Label("Choose PDF File", systemImage: "folder")
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var analysisContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(documentName)
                .font(.headline)
                .lineLimit(1)

            HStack(spacing: 12) {
                summaryCard(
                    title: "Total Pages",
                    count: totalPages,
                    color: .blue,
                    icon: "doc.text"
                )

                summaryCard(
                    title: "Colour",
                    count: colourCount,
                    color: .orange,
                    icon: "paintpalette"
                )

                summaryCard(
                    title: "Black & White",
                    count: blackAndWhiteCount,
                    color: .gray,
                    icon: "doc.text.image"
                )

                summaryCard(
                    title: "Review",
                    count: reviewCount,
                    color: .purple,
                    icon: "eye"
                )
            }

            Divider()

            printOptions

            Divider()

            Text("Page Analysis")
                .font(.title3)
                .fontWeight(.semibold)

            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(pageResults) { result in
                        pageRow(result)
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .padding()
    }

    private var printOptions: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker("Print mode", selection: $selectedPrintMode) {
                    ForEach(SmartPrintMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .frame(maxWidth: 310)

                Spacer()

                Button {
                    preparePreview()
                } label: {
                    Label("Print Preview", systemImage: "printer")
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    pageResults.isEmpty ||
                    pageResults.count != document?.pageCount
                )
            }

            if selectedPrintMode == .selectedPages {
                TextField(
                    "Page numbers, e.g. 1, 3-5, 8",
                    text: $selectedPageNumbers
                )
                .textFieldStyle(.roundedBorder)
                .frame(maxWidth: 310)
            }
        }
    }

    private func summaryCard(
        title: String,
        count: Int,
        color: Color,
        icon: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(color)

            Text("\(count)")
                .font(.title)
                .fontWeight(.bold)

            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func pageRow(_ result: PageColourResult) -> some View {
        let pageNumber = result.pageNumber
        let selectedType = effectiveType(for: result)

        return HStack(alignment: .top, spacing: 15) {
            Group {
                if let thumbnail = thumbnails[pageNumber] {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(systemName: "doc")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 95, height: 125)
            .background(Color.gray.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 7))

            VStack(alignment: .leading, spacing: 8) {
                Text("Page \(pageNumber)")
                    .font(.headline)

                Text(selectedType.title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(typeColor(selectedType))

                Text(result.message)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(
                    "Colour content: \(result.colourPercentage, specifier: "%.2f")%"
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                if let text = recognizedText[pageNumber],
                   !text.isEmpty {
                    DisclosureGroup("Recognized Text") {
                        ScrollView {
                            Text(text)
                                .font(.caption)
                                .textSelection(.enabled)
                                .frame(
                                    maxWidth: .infinity,
                                    alignment: .leading
                                )
                                .padding(.vertical, 5)
                        }
                        .frame(maxHeight: 180)
                    }
                    .font(.caption)
                } else if recognizedText[pageNumber] == nil {
                    Text("OCR processing...")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else {
                    Text("No text recognized")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 10)

            VStack(alignment: .leading, spacing: 6) {
                Text("Print Mode")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Picker(
                    "Print Mode",
                    selection: Binding(
                        get: {
                            overrides[pageNumber] ?? result.type
                        },
                        set: {
                            overrides[pageNumber] = $0
                        }
                    )
                ) {
                    ForEach(PageColourType.allCases) { type in
                        Text(type.title).tag(type)
                    }
                }
                .labelsHidden()
                .frame(width: 125)
            }
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.gray.opacity(0.15), lineWidth: 1)
        }
    }

    private func typeColor(_ type: PageColourType) -> Color {
        switch type {
        case .colour:
            return .orange
        case .blackAndWhite:
            return .secondary
        case .review:
            return .purple
        }
    }

    private func parseSelectedPages() -> Set<Int>? {
        let normalized = selectedPageNumbers
            .replacingOccurrences(of: "–", with: "-")

        let parts = normalized.split(separator: ",").map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard !parts.isEmpty else {
            return nil
        }

        var pages = Set<Int>()

        for part in parts {
            let rangeParts = part.split(
                separator: "-",
                omittingEmptySubsequences: false
            )

            if rangeParts.count == 1 {
                guard let page = Int(rangeParts[0]),
                      page >= 1,
                      page <= totalPages else {
                    return nil
                }
                pages.insert(page)
            } else if rangeParts.count == 2 {
                guard let first = Int(
                          rangeParts[0].trimmingCharacters(in: .whitespaces)
                      ),
                      let last = Int(
                          rangeParts[1].trimmingCharacters(in: .whitespaces)
                      ),
                      first >= 1,
                      first <= last,
                      last <= totalPages else {
                    return nil
                }

                for page in first...last {
                    pages.insert(page)
                }
            } else {
                return nil
            }
        }

        return pages.isEmpty ? nil : pages
    }

    private func preparePreview() {
        guard let document,
              document.pageCount == pageResults.count else {
            statusMessage =
                "Please wait for page analysis to finish."
            return
        }

        var requestedPages: Set<Int>?

        if selectedPrintMode == .selectedPages {
            guard let parsed = parseSelectedPages() else {
                statusMessage =
                    "Enter valid page numbers, such as 1, 3-5, 8."
                return
            }
            requestedPages = parsed
        }

        var groups: [PrintGroup] = []

        for result in pageResults.sorted(
            by: { $0.pageNumber < $1.pageNumber }
        ) {
            let page = result.pageNumber
            let type = effectiveType(for: result)
            var grayscale = false

            switch selectedPrintMode {
            case .smart:
                grayscale = type == .blackAndWhite

            case .allColour:
                grayscale = false

            case .allBlackAndWhite:
                grayscale = true

            case .colourPagesOnly:
                guard type == .colour else { continue }

            case .blackAndWhitePagesOnly:
                guard type == .blackAndWhite else { continue }
                grayscale = true

            case .selectedPages:
                guard requestedPages?.contains(page) == true else {
                    continue
                }
                grayscale = type == .blackAndWhite
            }

            if let lastGroup = groups.last,
               lastGroup.grayscale == grayscale,
               let previousPage = lastGroup.pageNumbers.last,
               previousPage + 1 == page {
                groups[groups.count - 1] = PrintGroup(
                    id: lastGroup.id,
                    pageNumbers: lastGroup.pageNumbers + [page],
                    grayscale: grayscale
                )
            } else {
                groups.append(
                    PrintGroup(
                        id: page,
                        pageNumbers: [page],
                        grayscale: grayscale
                    )
                )
            }
        }

        guard !groups.isEmpty else {
            statusMessage = "No pages match this print choice."
            return
        }

        previewGroups = groups
        showPrintPreview = true
    }

    private var printPreview: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Print Preview")
                .font(.title2)
                .fontWeight(.bold)

            Text(documentName)
                .foregroundStyle(.secondary)

            Text(selectedPrintMode.rawValue)
                .font(.headline)

            List {
                ForEach(previewGroups) { group in
                    HStack {
                        Image(
                            systemName: group.grayscale
                                ? "doc.text"
                                : "paintpalette"
                        )
                        .foregroundStyle(
                            group.grayscale ? .gray : .orange
                        )

                        Text("Pages \(group.pageRange)")

                        Spacer()

                        Text(group.modeName)
                            .fontWeight(.medium)

                        Text("\(group.pageNumbers.count) pages")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .frame(minHeight: 230)

            Text(
                "Consecutive page groups are listed in PDF order. Review pages in Smart Print use colour mode."
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            HStack {
                Spacer()

                Button("Close") {
                    showPrintPreview = false
                }

                Button("Continue to Print") {
                    showPrintPreview = false
                    submitPrintJobs()
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 620, height: 480)
    }

    private func submitPrintJobs() {
        guard let pdfDocument = document else {
            statusMessage = "Please open a PDF first."
            return
        }

        let printInfo =
            NSPrintInfo.shared.copy() as! NSPrintInfo

        printInfo.horizontalPagination = .fit
        printInfo.verticalPagination = .fit
        printInfo.isHorizontallyCentered = true
        printInfo.isVerticallyCentered = true

        let panel = NSPrintPanel()

        guard panel.runModal(with: printInfo) ==
                NSApplication.ModalResponse.OK.rawValue else {
            statusMessage = "Printing cancelled."
            return
        }

        var submitted = 0

        for group in previewGroups {
            var jobPages: [(PDFPage, Bool)] = []

            for pageNumber in group.pageNumbers {
                guard let page = pdfDocument.page(at: pageNumber - 1) else {
                    statusMessage =
                        "Could not load page \(pageNumber)."
                    return
                }
                jobPages.append((page, group.grayscale))
            }

            let jobInfo =
                printInfo.copy() as! NSPrintInfo

            jobInfo.printSettings["ColorModel"] =
                group.grayscale ? "Gray" : "RGB"

            let printView = PDFPrintView(
                pages: jobPages,
                printInfo: jobInfo
            )

            let operation = NSPrintOperation(
                view: printView,
                printInfo: jobInfo
            )

            operation.jobTitle =
                "SmartPrintAI - \(group.modeName) - Pages \(group.pageRange) [SPAI:\(queueToken)]"

            operation.showsPrintPanel = false
            operation.showsProgressPanel = true

            guard operation.run() else {
                statusMessage =
                    "Printing stopped after \(submitted) job(s)."
                return
            }

            submitted += 1
        }

        statusMessage =
            "\(submitted) print job(s) submitted."
    }

    private var printQueueView: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("SmartPrintAI Print Queue")
                    .font(.title2)
                    .fontWeight(.bold)

                Spacer()

                Button("Refresh") {
                    refreshPrintQueue()
                }
                .disabled(isRefreshingQueue)
            }

            Text("\(printQueueJobs.count) active SmartPrintAI job(s)")
                .foregroundStyle(.secondary)

            if printQueueJobs.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "printer")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)

                    Text("No active SmartPrintAI jobs")

                    Text(queueStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(printQueueJobs) { job in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(job.title)
                            .fontWeight(.medium)

                        Text("Job \(job.id) · \(job.status)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }
            }

            Text(queueStatus)
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            HStack {
                Button(
                    "Cancel SmartPrintAI Jobs",
                    role: .destructive
                ) {
                    cancelSmartPrintJobs()
                }
                .disabled(
                    printQueueJobs.isEmpty ||
                    isRefreshingQueue
                )

                Spacer()

                Button("Close") {
                    showPrintQueue = false
                }
            }
        }
        .padding(22)
        .frame(width: 600, height: 440)
    }

    private func refreshPrintQueue() {
        guard !isRefreshingQueue else { return }

        isRefreshingQueue = true
        let token = queueToken

        DispatchQueue.global(qos: .userInitiated).async {
            var rawJobs: UnsafeMutablePointer<cups_job_t>?
            let count = SPGetActiveJobs(&rawJobs)

            var found: [SmartPrintQueueJob] = []

            if count > 0, let rawJobs {
                defer {
                    SPFreeJobs(Int32(count), rawJobs)
                }

                let marker = " [SPAI:\(token)]"

                for index in 0..<count {
                    guard
                        let titlePointer = SPJobTitle(
                            rawJobs,
                            Int32(index)
                        ),
                        let printerPointer = SPJobPrinter(
                            rawJobs,
                            Int32(index)
                        )
                    else {
                        continue
                    }

                    let title = String(cString: titlePointer)

                    guard title.hasPrefix("SmartPrintAI - "),
                          title.hasSuffix(marker) else {
                        continue
                    }

                    found.append(
                        SmartPrintQueueJob(
                            id: Int(
                                SPJobID(rawJobs, Int32(index))
                            ),
                            printer: String(cString: printerPointer),
                            title: title.replacingOccurrences(
                                of: marker,
                                with: ""
                            ),
                            state: Int(
                                SPJobState(rawJobs, Int32(index))
                            )
                        )
                    )
                }
            }

            DispatchQueue.main.async {
                printQueueJobs = found
                queueStatus = count < 0
                    ? "Could not read the printer queue."
                    : "Queue updated."
                isRefreshingQueue = false
            }
        }
    }

    private func cancelSmartPrintJobs() {
        let confirmation = NSAlert()
        confirmation.messageText = "Cancel SmartPrintAI jobs?"
        confirmation.informativeText =
            "Only active jobs from this SmartPrintAI installation will be cancelled."
        confirmation.addButton(withTitle: "Keep Jobs")
        confirmation.addButton(
            withTitle: "Cancel SmartPrintAI Jobs"
        )

        guard confirmation.runModal() ==
                .alertSecondButtonReturn else {
            return
        }

        isRefreshingQueue = true
        let token = queueToken

        DispatchQueue.global(qos: .userInitiated).async {
            var rawJobs: UnsafeMutablePointer<cups_job_t>?
            let count = SPGetActiveJobs(&rawJobs)

            var cancelled = 0
            var failed = 0

            if count > 0, let rawJobs {
                defer {
                    SPFreeJobs(Int32(count), rawJobs)
                }

                let marker = " [SPAI:\(token)]"

                for index in 0..<count {
                    guard
                        let titlePointer = SPJobTitle(
                            rawJobs,
                            Int32(index)
                        ),
                        let printerPointer = SPJobPrinter(
                            rawJobs,
                            Int32(index)
                        )
                    else {
                        continue
                    }

                    let title = String(cString: titlePointer)

                    guard title.hasPrefix("SmartPrintAI - "),
                          title.hasSuffix(marker) else {
                        continue
                    }

                    let printer = String(cString: printerPointer)
                    let jobID = SPJobID(rawJobs, Int32(index))

                    if printer.withCString({
                        SPCancelJob($0, jobID)
                    }) != 0 {
                        cancelled += 1
                    } else {
                        failed += 1
                    }
                }
            }

            DispatchQueue.main.async {
                queueStatus = count < 0
                    ? "Could not access the printer queue."
                    : "\(cancelled) cancelled, \(failed) failed."

                isRefreshingQueue = false
                refreshPrintQueue()
            }
        }
    }

    private func loadPDF(from url: URL) {
        let accessGranted =
            url.startAccessingSecurityScopedResource()

        document = nil
        documentName = url.lastPathComponent
        pageResults.removeAll()
        thumbnails.removeAll()
        overrides.removeAll()
        recognizedText.removeAll()
        statusMessage = "Preparing PDF..."

        DispatchQueue.global(qos: .userInitiated).async {
            guard let pdfDocument = PDFDocument(url: url) else {
                if accessGranted {
                    url.stopAccessingSecurityScopedResource()
                }

                DispatchQueue.main.async {
                    statusMessage = "Could not read this PDF."
                }
                return
            }

            let results = PageColourDetector.analyze(
                document: pdfDocument
            )

            var generatedThumbnails: [Int: NSImage] = [:]

            for index in 0..<pdfDocument.pageCount {
                guard let page = pdfDocument.page(at: index) else {
                    continue
                }

                generatedThumbnails[index + 1] = page.thumbnail(
                    of: CGSize(width: 250, height: 330),
                    for: .mediaBox
                )
            }

            DispatchQueue.main.async {
                document = pdfDocument
                pageResults = results
                thumbnails = generatedThumbnails
                statusMessage =
                    "Page analysis complete. Recognizing text..."
            }

            for index in 0..<pdfDocument.pageCount {
                guard let page = pdfDocument.page(at: index) else {
                    continue
                }

                let pageNumber = index + 1
                let text: String

                do {
                    let lines = try PDFTextRecognizer.recognizeText(
                        on: page
                    )
                    text = lines.joined(separator: "\n")
                } catch {
                    text = ""
                }

                DispatchQueue.main.async {
                    recognizedText[pageNumber] = text
                    statusMessage =
                        "Recognizing text: \(pageNumber)/\(pdfDocument.pageCount)"
                }
            }

            if accessGranted {
                url.stopAccessingSecurityScopedResource()
            }

            DispatchQueue.main.async {
                statusMessage = "Analysis completed."
            }
        }
    }
}
