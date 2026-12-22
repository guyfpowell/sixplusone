import Foundation
import Testing
@testable import SixPlusOneEngine

@Suite struct EngineTests {
    @Test func sidesAreOpposites() {
        #expect(Side.black.opponent == .white)
        #expect(Side.white.opponent == .black)
    }

    @Test func outcomesAndStatesSurviveCoding() throws {
        for outcome in [Outcome.ongoing, .win(.white), .draw] {
            let data = try JSONEncoder().encode(outcome)
            #expect(try JSONDecoder().decode(Outcome.self, from: data) == outcome)
        }
        let state = Nim(bonusForEmptying: true).initialState()
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(Nim.State.self, from: data) == state)
    }

    @Test func theGeneratorIsFixedForASeed() {
        // Published SplitMix64 output for a seed of 0.
        var generator = SeededGenerator(seed: 0)
        #expect(generator.next() == 0xE220_A839_7B1D_CDAF)
        #expect(generator.next() == 0x6E78_9E6A_A1B9_65F4)
        for _ in 0..<1_000 {
            #expect((0..<7).contains(generator.index(below: 7)))
            let unit = generator.unit()
            #expect(unit >= 0 && unit < 1)
        }
    }

    @Test(arguments: [SearchMethod.alphaBeta, .monteCarlo])
    func levelsGetStronger(method: SearchMethod) {
        let easy = LevelSettings.standard(.easy, method: method)
        let medium = LevelSettings.standard(.medium, method: method)
        let hard = LevelSettings.standard(.hard, method: method)
        #expect(easy.chance > medium.chance && medium.chance > hard.chance)
        #expect(easy.margin > medium.margin && medium.margin > hard.margin)
        #expect(easy.limits.time! < medium.limits.time! && medium.limits.time! < hard.limits.time!)
        #expect(NoughtsAndCrosses(method: method).settings(for: .easy) == easy)
    }

    @Test(arguments: [SearchMethod.alphaBeta, .monteCarlo], Level.allCases)
    func theComputerWinsWhenItCan(method: SearchMethod, level: Level) async throws {
        let oxo = NoughtsAndCrosses(method: method)
        let computer = ComputerPlayer(game: oxo, level: level)
        let result = try await computer.think(about: oxo.state("XX. OO. ..."), seed: 1)
        #expect(result?.move == 2)
    }

    @Test func theComputerHasNothingToSayOnceTheGameIsOver() async throws {
        let oxo = NoughtsAndCrosses()
        let result = try await ComputerPlayer(game: oxo, level: .hard)
            .think(about: oxo.state("XXX OO. ..."), seed: 1)
        #expect(result == nil)
    }

    @Test(arguments: [SearchMethod.alphaBeta, .monteCarlo])
    func theComputerCanBeCancelled(method: SearchMethod) async throws {
        var game = Endless()
        game.method = method
        let computer = ComputerPlayer(game: game, level: .hard)
        let task = Task { try await computer.think(about: 0, seed: 1) }
        try await Task.sleep(for: .milliseconds(50))
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
