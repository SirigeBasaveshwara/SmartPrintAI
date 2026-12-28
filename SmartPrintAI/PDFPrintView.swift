
import AppKit
import PDFKit

final class PDFPrintView: NSView {

    private let pages: [(PDFPage, Bool)]
    private let paperSize: NSSize

    init(pages: [(PDFPage, Bool)], printInfo: NSPrintInfo) {
        self.pages = pages
        self.paperSize = printInfo.paperSize

        super.init(
            frame: NSRect(
                origin: .zero,
                size: printInfo.paperSize
            )
        )
    }

    convenience init(document: PDFDocument, printInfo: NSPrintInfo) {

        let pages: [(PDFPage, Bool)] =
            (0..<document.pageCount).compactMap { index in

                guard let page = document.page(at: index) else {
                    return nil
                }

                return (page, false)
            }

        self.init(pages: pages, printInfo: printInfo)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool {
        false
    }

    override func knowsPageRange(_ range: NSRangePointer) -> Bool {

        range.pointee = NSRange(
            location: 1,
            length: pages.count
        )

        return true
    }

    override func rectForPage(_ page: Int) -> NSRect {

        NSRect(origin: .zero, size: paperSize)
    }

    override func draw(_ dirtyRect: NSRect) {

        let currentPage = NSPrintOperation.current?.currentPage ?? 1

        guard pages.indices.contains(currentPage - 1),
              let context = NSGraphicsContext.current?.cgContext
        else {
            return
        }

        let (page, grayscale) = pages[currentPage - 1]

        let pageBounds = page.bounds(for: .mediaBox)

        let target = NSRect(
            origin: .zero,
            size: paperSize
        ).insetBy(dx: 36, dy: 36)

        guard pageBounds.width > 0,
              pageBounds.height > 0
        else {
            return
        }

        let scale = min(
            target.width / pageBounds.width,
            target.height / pageBounds.height
        )

        let width = pageBounds.width * scale
        let height = pageBounds.height * scale

        let drawRect = CGRect(
            x: target.midX - width / 2,
            y: target.midY - height / 2,
            width: width,
            height: height
        )

        context.saveGState()

        defer {
            context.restoreGState()
        }

        context.setFillColor(gray: 1, alpha: 1)

        context.fill(
            CGRect(origin: .zero, size: paperSize)
        )

        if grayscale {

            let image = page.thumbnail(
                of: NSSize(
                    width: pageBounds.width * 3,
                    height: pageBounds.height * 3
                ),
                for: .mediaBox
            )

            guard let cgImage = image.cgImage(
                forProposedRect: nil,
                context: nil,
                hints: nil
            ) else {
                return
            }

            let graySpace = CGColorSpaceCreateDeviceGray()

            guard let grayContext = CGContext(
                data: nil,
                width: cgImage.width,
                height: cgImage.height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: graySpace,
                bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else {
                return
            }

            let imageRect = CGRect(
                x: 0,
                y: 0,
                width: CGFloat(cgImage.width),
                height: CGFloat(cgImage.height)
            )

            grayContext.setFillColor(gray: 1, alpha: 1)
            grayContext.fill(imageRect)
            grayContext.draw(cgImage, in: imageRect)

            if let grayImage = grayContext.makeImage() {
                context.draw(grayImage, in: drawRect)
            }

        } else {

            context.translateBy(
                x: drawRect.minX,
                y: drawRect.minY
            )

            context.scaleBy(x: scale, y: scale)

            context.translateBy(
                x: -pageBounds.minX,
                y: -pageBounds.minY
            )

            page.draw(with: .mediaBox, to: context)
        }
    }
}
