import SwiftUI
import Testing
import UIKit
import Vision
@testable import SixPlusOne

/// Lays a view out in a real window and reads back the text that is drawn on it.
/// The window is drawn to an image and the text on it recognised, so what is checked is what a person sees.
@MainActor
enum Laid {
    struct Line {
        let text: String
        /// In points, from the top left of the screen.
        let frame: CGRect
    }

    struct Screen {
        let name: String
        let size: CGSize
        let top: CGFloat
        let bottom: CGFloat
    }

    static let screens = [
        Screen(name: "iPhone SE", size: CGSize(width: 375, height: 667), top: 20, bottom: 0),
        Screen(name: "iPhone", size: CGSize(width: 393, height: 852), top: 59, bottom: 34),
        Screen(name: "iPad", size: CGSize(width: 820, height: 1180), top: 24, bottom: 20),
    ]

    /// The text on screen once `view` has settled, top to bottom.
    static func lines<V: View>(_ view: V, on screen: Screen, dark: Bool = false,
                               turned degrees: Double = 0) -> [Line] {
        let root = Turned(degrees: degrees) { view }
            .environment(\.sheetEdgeInset, screen.bottom)
            .environment(\.sheetTopInset, screen.top)
            .background(Color(white: dark ? 0.1 : 0.9).ignoresSafeArea())
            .ignoresSafeArea()
        let host = UIHostingController(rootView: root)
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        let window = scene.map { UIWindow(windowScene: $0) } ?? UIWindow()
        window.frame = CGRect(origin: .zero, size: screen.size)
        window.overrideUserInterfaceStyle = dark ? .dark : .light
        window.rootViewController = host
        window.makeKeyAndVisible()
        for _ in 0..<5 {
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 3
        let image = UIGraphicsImageRenderer(size: screen.size, format: format).image { _ in
            window.drawHierarchy(in: CGRect(origin: .zero, size: screen.size), afterScreenUpdates: true)
        }
        let measured = "window \(window.bounds.size) view \(host.view.bounds.size) scene \(window.windowScene?.screen.bounds.size ?? .zero)"
        window.isHidden = true
        defer { note += " " + measured }
        return read(image, size: screen.size, turned: degrees)
    }

    nonisolated(unsafe) static var note = ""

    /// The image turned back the way up its content faces, so that it can be read.
    private static func upright(_ image: UIImage, turned degrees: Double) -> UIImage {
        guard degrees != 0 else { return image }
        let size = image.size
        let sideways = abs(degrees) == 90
        let newSize = sideways ? CGSize(width: size.height, height: size.width) : size
        return UIGraphicsImageRenderer(size: newSize, format: image.imageRendererFormat).image { context in
            let cg = context.cgContext
            cg.translateBy(x: newSize.width / 2, y: newSize.height / 2)
            cg.rotate(by: CGFloat(-degrees) * .pi / 180)
            image.draw(at: CGPoint(x: -size.width / 2, y: -size.height / 2))
        }
    }

    private static func read(_ original: UIImage, size: CGSize, turned degrees: Double) -> [Line] {
        guard let cgImage = upright(original, turned: degrees).cgImage else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        note = ""
        do { try VNImageRequestHandler(cgImage: cgImage).perform([request]) } catch {
            note = "vision error \(error)"
        }
        if let data = cgImage.dataProvider?.data, let bytes = CFDataGetBytePtr(data) {
            var seen = Set<UInt32>()
            for offset in stride(from: 0, to: CFDataGetLength(data) - 4, by: 4 * 37) {
                seen.insert(UInt32(bytes[offset]) << 16 | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2]))
            }
            note += " colours \(seen.count)"
            // Dark pixels in each band of 40 points, to see where the ink is.
            var bands = [Int](repeating: 0, count: cgImage.height / 120 + 1)
            let bytesPerRow = cgImage.bytesPerRow
            for y in stride(from: 0, to: cgImage.height, by: 2) {
                for x in stride(from: 0, to: cgImage.width, by: 2) {
                    let o = y * bytesPerRow + x * 4
                    if Int(bytes[o]) + Int(bytes[o + 1]) + Int(bytes[o + 2]) < 240 { bands[y / 120] += 1 }
                }
            }
            note += " ink \(bands)"
        }
        note += " image \(cgImage.width)x\(cgImage.height) results \(request.results?.count ?? -1)"
        let turnedSideways = abs(degrees) == 90
        let upright = turnedSideways ? CGSize(width: size.height, height: size.width) : size
        return (request.results ?? []).compactMap { observation in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            let box = observation.boundingBox
            return Line(text: text, frame: CGRect(x: box.minX * upright.width,
                                                  y: (1 - box.maxY) * upright.height,
                                                  width: box.width * upright.width,
                                                  height: box.height * upright.height))
        }
        .sorted { (($0.frame.minY / 10).rounded(), $0.frame.minX) < (($1.frame.minY / 10).rounded(), $1.frame.minX) }
    }

    /// Letters and digits only, with the pairs that text recognition mixes up made the same.
    static func squash(_ text: String) -> [Character] {
        text.lowercased().unicodeScalars
            .filter { CharacterSet.alphanumerics.contains($0) }
            .map { scalar -> Character in
                switch scalar {
                case "l", "i", "1": "1"
                case "o", "0": "0"
                default: Character(scalar)
                }
            }
    }

    /// Where `wanted` ends in `haystack`, allowing a few misread letters, searching from `start`.
    static func find(_ wanted: [Character], in haystack: [Character], from start: Int) -> Int? {
        guard !wanted.isEmpty, start < haystack.count else { return nil }
        let allowed = (wanted.count + 3) / 7
        // Approximate substring matching: a column of edit distances, free to start anywhere.
        var column = Array(0...wanted.count)
        for index in start..<haystack.count {
            var diagonal = column[0]
            column[0] = 0
            for row in 1...wanted.count {
                let above = column[row]
                column[row] = min(column[row] + 1, column[row - 1] + 1,
                                  diagonal + (wanted[row - 1] == haystack[index] ? 0 : 1))
                diagonal = above
            }
            if column[wanted.count] <= allowed { return index + 1 }
        }
        return nil
    }

    /// What is missing, out of order, or off the screen. Empty when the sheet is right.
    /// Each of `expected` is text that must be there, in that order from the top.
    static func problems(_ lines: [Line], expected: [String], on screen: Screen, geometry: Bool = true) -> [String] {
        var problems: [String] = []
        let everything = squash(lines.map(\.text).joined())
        var cursor = 0
        for text in expected {
            let wanted = squash(text)
            if let end = find(wanted, in: everything, from: cursor) {
                cursor = end
            } else if find(wanted, in: everything, from: 0) != nil {
                problems.append("“\(text)” is out of order; found \(lines.map(\.text))")
            } else {
                problems.append("missing “\(text)”; found \(lines.map { "\($0.text)@\(Int($0.frame.minX)),\(Int($0.frame.minY))" }) \(note)")
            }
        }
        if geometry {
            for line in lines {
                if line.frame.minY < screen.top - 1 { problems.append("“\(line.text)” is under the status bar") }
                if line.frame.maxY > screen.size.height - screen.bottom + 1 {
                    problems.append("“\(line.text)” is below the screen edge")
                }
            }
        }
        return problems
    }
}

struct SheetLayoutTests {
    private let draughts = EditionInfo.all(region: .unitedKingdom)[5]

    private func check<V: View>(_ name: String, _ make: () -> V, expected: [String],
                                sheetHeight: CGFloat? = nil, rotated: Bool = true, geometry: Bool = true) async {
        await MainActor.run {
            for screen in Laid.screens {
                for dark in [false, true] {
                    let items = Laid.lines(make(), on: screen, dark: dark)
                    let bad = Laid.problems(items, expected: expected, on: screen, geometry: geometry)
                    #expect(bad.isEmpty, "\(name), \(screen.name), \(dark ? "dark" : "light"): \(bad)")
                    if let sheetHeight, let top = items.map(\.frame.minY).min() {
                        // Only as tall as its content: nothing high above the first line.
                        #expect(top > screen.size.height - sheetHeight - screen.bottom,
                                "\(name), \(screen.name): the sheet starts at \(top), far above its content")
                    }
                }
                guard rotated else { continue }
                // Table mode: from the far player's edge, upside down.
                let items = Laid.lines(make(), on: Laid.Screen(name: screen.name, size: screen.size,
                                                               top: screen.bottom, bottom: screen.top), turned: 180)
                let bad = Laid.problems(items, expected: expected, on: screen, geometry: false)
                #expect(bad.isEmpty, "\(name), \(screen.name), turned 180: \(bad)")
            }
        }
    }

    @Test func theMenuShowsEveryChoice() async {
        await check("menu", {
            MenuSheet(title: "No.1 Four in a Row. Guy v Gemma", resume: {}, rules: {}, save: {}, resign: {})
        }, expected: ["No.1 Four in a Row. Guy v Gemma", "Resume", "Rules", "Save and leave", "Resign"], sheetHeight: 420)
    }

    @Test func theMenuOfAFreeGameSaysLeave() async {
        await check("free menu", {
            MenuSheet(title: "No.6 Draughts. Guy v Gemma", resume: {}, rules: {}, save: {}, resign: {},
                      savesGame: false)
        }, expected: ["No.6 Draughts. Guy v Gemma", "Resume", "Rules", "Leave", "Resign"], sheetHeight: 420)
    }

    @Test func theRulesShowTheTitleTheRulesAndDone() async {
        for edition in EditionInfo.all(region: .unitedKingdom) {
            let first = RulesText.sections(for: edition.number)[0].heading
            await check("rules \(edition.number)", {
                RulesSheet(edition: edition, done: {})
            }, expected: [edition.title, first, "Done"])
        }
    }

    @Test func theRulesScrollAndDoneStaysInViewWhenThereIsLittleRoom() async {
        await MainActor.run {
            let landscape = [
                Laid.Screen(name: "iPhone SE landscape", size: CGSize(width: 667, height: 375), top: 0, bottom: 0),
                Laid.Screen(name: "iPhone landscape", size: CGSize(width: 852, height: 393), top: 0, bottom: 21),
            ]
            for screen in landscape {
                let lines = Laid.lines(RulesSheet(edition: draughts, done: {}), on: screen)
                let bad = Laid.problems(lines, expected: [draughts.title, "Done"], on: screen)
                #expect(bad.isEmpty, "\(screen.name): \(bad)")
                // The rules do not all fit, so they are cut off by the scroll view, not squeezed.
                let seen = Laid.squash(lines.map(\.text).joined())
                let last = Laid.squash(RulesText.sections(for: draughts.number).last!.heading)
                #expect(Laid.find(last, in: seen, from: 0) == nil, "\(screen.name): all the rules fit, so nothing scrolls")
            }
        }
    }

    @Test func theResultShowsTheScoresAndBothButtons() async {
        let eva = PlayerRef(id: UUID(), name: "Eva")
        let sam = PlayerRef(id: UUID(), name: "Sam")
        var rivalry = Rivalry(first: eva, second: sam, firstWins: 14, secondWins: 12, draws: 3)
        rivalry.streak = Rivalry.Streak(winner: sam, count: 5)
        let result = ResultSummary(edition: "No.6 Draughts", end: GameEnd(winner: .far, resigned: false),
                                   rivalry: rivalry, drawReason: nil)
        await check("result", {
            ResultSheet(result: result, rematch: {}, done: {})
        }, expected: ["No.6 Draughts", "Sam wins", "EVA", "14", "3 drawn", "Sam has won five straight",
                      "Rematch", "Done"], sheetHeight: 620, rotated: false)
    }

    @Test func aDrawnResultShowsItsReason() async {
        let eva = PlayerRef(id: UUID(), name: "Eva")
        let sam = PlayerRef(id: UUID(), name: "Sam")
        let rivalry = Rivalry(first: eva, second: sam, firstWins: 1, secondWins: 1, draws: 1)
        let result = ResultSummary(edition: "No.1 Four in a Row", end: GameEnd(winner: nil, resigned: false),
                                   rivalry: rivalry, drawReason: "The board is full.")
        await check("drawn", {
            ResultSheet(result: result, rematch: {}, done: {})
        }, expected: ["No.1 Four in a Row", "Drawn", "EVA", "1 drawn", "The board is full.", "Rematch", "Done"], sheetHeight: 620, rotated: false)
    }

    @Test func theEndOfAFreeGameOffersKeepingBuyingAndDone() async {
        let access = Access(used: [6])
        await check("end of a free game", {
            FreeGameEndSheet(edition: draughts, access: access, price: nil, title: "Alex wins",
                             keep: {}, buy: {}, done: {})
        }, expected: ["No.6 Draughts", "Alex wins", "That was your free game of Draughts.",
                      "Keep Draughts as your One", "Get all seven", "Done"], sheetHeight: 640, rotated: false)
    }

    @Test func theEndOfAFreeGameWithAOneAlreadyKeptOffersTheOtherSix() async {
        let access = Access(one: 1, used: [6])
        await check("end of a free game, One kept", {
            FreeGameEndSheet(edition: draughts, access: access, price: "A price", title: "Alex wins",
                             keep: {}, buy: {}, done: {})
        }, expected: ["No.6 Draughts", "Alex wins", "That was your free game of Draughts.",
                      "Get the other six, A price", "Done"], sheetHeight: 640, rotated: false)
    }

    @Test func theFreeGameSheetAtHomeSaysWhatToDo() async {
        let access = Access(used: [6])
        for price in [nil, "A price"] {
            await check("free game at home", {
                FreeGameOverSheet(edition: draughts, access: access, price: price, keep: {}, buy: {})
            }, expected: ["No.6 Draughts", "You’ve played your free game of Draughts.",
                          "Keep it as your One and it’s always free", "Keep Draughts as your One",
                          "Get all seven"], rotated: false, geometry: false)
        }
    }

    @Test func theFreeGameSheetAtHomeWithAOneKeptOffersTheOtherSix() async {
        let access = Access(one: 1, used: [6])
        await check("free game at home, One kept", {
            FreeGameOverSheet(edition: draughts, access: access, price: nil, keep: {}, buy: {})
        }, expected: ["No.6 Draughts", "You’ve played your free game of Draughts.", "Get the other six"], rotated: false, geometry: false)
    }

    @Test func theDuoNoticeShowsAllItsLines() async {
        await check("Duo notice", {
            BottomSheetNotice(caption: "No.3 Mancala", title: "Open to play.",
                              note: "Every game is played on the inside screen.")
        }, expected: ["No.3 Mancala", "Open to play.", "Every game is played on the inside screen."],
                    sheetHeight: 300)
    }

    @Test func theResignDialogShowsItsQuestionAndBothButtons() async {
        await check("resign", {
            ResignDialog(winner: "Sam", cancel: {}, resign: {})
        }, expected: ["Resign?", "Sam wins this game", "Cancel"])
        // The two buttons share a row, so which is read first is not the point; both must be there.
        await check("resign button", {
            ResignDialog(winner: "Sam", cancel: {}, resign: {})
        }, expected: ["Resign?", "Sam wins this game", "Resign"])
    }
}
