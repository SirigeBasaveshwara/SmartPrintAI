# SmartPrintAI

SmartPrintAI is a native macOS app for reviewing a PDF and choosing how its pages should be printed. It estimates which pages contain colour, lets you correct classifications, and prepares print jobs in colour or grayscale.

## Features

- Open a PDF and inspect page thumbnails and colour analysis.
- Classify pages as colour, black and white, or needing review.
- Override a page’s classification before printing.
- Preview print groups in Smart Print, All Colour, All Black & White, Colour Pages Only, Black & White Pages Only, or Selected Pages modes.
- Submit print jobs through macOS printing and view or cancel jobs created by the current app session.

Colour detection is an estimate based on rendered page pixels. Review pages marked for review before sending a print job.

## Requirements

- macOS 27 or later (the project’s current deployment target is macOS 27.0).
- Xcode 27.3 or later.
- A configured printer for physical printing. You can still open and analyze PDFs without one.

## Setup

1. Clone this repository.
2. Open `SmartPrintAI.xcodeproj` in Xcode.
3. Select the **SmartPrintAI** scheme and a Mac destination.
4. In the project’s **Signing & Capabilities** settings, choose your Apple Developer Team if Xcode requests one.
5. Build and run the app.

## Usage

1. Choose **Open PDF** and select a document.
2. Review the page counts, thumbnails, and detected page types. Change a page’s classification when needed.
3. Choose a print mode. For **Selected Pages**, enter page numbers or ranges (for example, `1, 3-5`).
4. Select **Print Preview** to inspect the colour and grayscale groups.
5. Start printing from the preview. Use **Print Queue** to refresh or cancel jobs submitted by this app session.

PDF files are opened from their existing location and are not included in this repository.

## Project layout

- `SmartPrintAI/` — app interface, PDF analysis, text recognition, and print rendering.
- `SmartPrintAITests/` — unit test target.
- `SmartPrintAIUITests/` — UI test target.
- `SmartPrintAI.xcodeproj/` — Xcode project.
