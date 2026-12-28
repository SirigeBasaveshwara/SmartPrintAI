import Foundation
import PDFKit
import Vision
import AppKit

struct PDFTextRecognizer {

    static func recognizeText(on page: PDFPage) throws -> [String] {

        let thumbnail = page.thumbnail(
            of: CGSize(width: 1200, height: 1600),
            for: .mediaBox
        )

        guard let cgImage = thumbnail.cgImage(
            forProposedRect: nil,
            context: nil,
            hints: nil
        ) else {
            return []
        }

        let request = VNRecognizeTextRequest()

        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true

        let handler = VNImageRequestHandler(
            cgImage: cgImage,
            options: [:]
        )

        try handler.perform([request])

        let observations = request.results ?? []

        return observations.compactMap { observation in
            observation.topCandidates(1).first?.string
        }
    }
}
