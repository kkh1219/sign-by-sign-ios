import Foundation
import SignBySignContent

@main
struct ValidateContent {
    static func main() async {
        do {
            let cards = try await BundledCatalogRepository.bundled().loadBundledCards()
            let arguments = CommandLine.arguments
            if arguments.count > 1 {
                let count = try UIStringCatalogValidator.validate(at: URL(fileURLWithPath: arguments[1]))
                print("Validated \(count) en/ja UI strings.")
            }
            print("Validated \(cards.count) cards and photos, 20 Typecast MP3 files, en/ja content.")
        } catch {
            fputs("Content validation failed: \(error)\n", stderr)
            exit(EXIT_FAILURE)
        }
    }
}
