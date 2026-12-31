// Plays made-up people through a week and asks whoever's on the other end to help them choose: swift run sweetwalk-picks [people] [seed]
// Each day starts with a line like {"asks":40,"day":1}. That many questions follow, one line each, exactly as a phone sends them.
// It then waits for as many lines back, in the same order: {"order":[2,1],"because":["kind"]}. An empty line, or anything that can't be read, is no answer.
// The last line is the summary.
import Foundation

let numbers = CommandLine.arguments.dropFirst().compactMap { Int($0) }
guard numbers.count == CommandLine.arguments.count - 1, numbers.count <= 2, (1...2000).contains(numbers.first ?? 40), (numbers.last ?? 1) >= 0 else { print("Usage: sweetwalk-picks [people] [seed]"); exit(2) }
let trial = Trial(people: numbers.first ?? 40, seed: UInt64(numbers.count == 2 ? numbers[1] : 1))
let summary = trial.play { day, asks in
    print(#"{"asks":\#(asks.count),"day":\#(day)}"#); asks.forEach { print($0) }
    fflush(nil)   // whoever answers is waiting for these. By the name stdout, Swift 6 refuses it on Linux
    return asks.map { _ in readLine() }
}
let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
print(String(decoding: try encoder.encode(summary), as: UTF8.self))
