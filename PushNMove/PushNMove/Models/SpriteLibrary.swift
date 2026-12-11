import Foundation

/// Original pixel-art subjects for "Create from Text".
///
/// Every sprite is drawn here by hand for Push N Move. Rows are written top
/// to bottom; `.` is empty, and each other letter maps to a color role.
/// The `P` role is the subject's main color, so a color word in the prompt
/// ("a blue cat") recolors it while the details keep their own colors.
nonisolated struct PixelSprite: Sendable, Identifiable {
    let id: String
    let name: String
    /// Words that pick this sprite (singular, lowercase).
    let keywords: [String]
    let rows: [String]
    let colors: [Character: String]

    /// The main color role that color words in the prompt replace.
    static let primaryRole: Character = "P"

    func artwork(primaryColor: LevelColor? = nil) -> ArtworkGrid {
        let width = rows.map(\.count).max() ?? 0
        var grid = ArtworkGrid(width: width, height: rows.count)
        for (y, row) in rows.enumerated() {
            for (x, role) in row.enumerated() where role != "." {
                if role == Self.primaryRole, let primaryColor {
                    grid[x, y] = primaryColor
                } else if let hex = colors[role] {
                    grid[x, y] = LevelColor(hex: hex)
                }
            }
        }
        return grid
    }
}

nonisolated enum SpriteLibrary {
    static let all: [PixelSprite] = [
        PixelSprite(
            id: "banana", name: "Banana",
            keywords: ["banana", "plantain"],
            rows: [
                "..........SS",
                "..........PP",
                ".........PPP",
                ".........PPD",
                "........PPPD",
                ".......PPPD.",
                "......PPPPD.",
                "....PPPPPD..",
                ".TPPPPPPD...",
                "..PPPPDD....",
                "...DDD......",
            ],
            colors: ["P": "#F4D03F", "D": "#C99A2E", "S": "#5D4126", "T": "#5D4126"]
        ),
        PixelSprite(
            id: "orange", name: "Orange",
            keywords: ["orange", "citrus"],
            rows: [
                "....SS.....",
                "...SLLS....",
                "..PPPPPPP..",
                ".PPPPPPPPP.",
                "PPPPHPPPPP.",
                "PPPPPPPPPPP",
                ".PPPPPPPPP.",
                ".PPPPPPPPP.",
                "..PPPPPPP..",
                "...PPPPP...",
                "....PPP....",
            ],
            colors: ["P": "#F28C28", "H": "#FFD36A", "S": "#5D4126", "L": "#4CAF50"]
        ),
        PixelSprite(
            id: "apple", name: "Apple",
            keywords: ["apple", "fruit"],
            rows: [
                ".....S.LL...",
                ".....SLLL...",
                "..PPPSPPP...",
                ".PPPPPPPPP..",
                "PPHPPPPPPPP.",
                "PHPPPPPPPPP.",
                "PPPPPPPPPPP.",
                "PPPPPPPPPPP.",
                ".PPPPPPPPP..",
                ".PPPPPPPPP..",
                "..PPP.PPP...",
            ],
            colors: ["P": "#D93A3A", "H": "#F28B82", "S": "#5D4126", "L": "#4CAF50"]
        ),
        PixelSprite(
            id: "heart", name: "Heart",
            keywords: ["heart", "love", "valentine"],
            rows: [
                ".PPP...PPP..",
                "PPPPP.PPPPP.",
                "PHHPPPPPPPP.",
                "PHPPPPPPPPP.",
                "PPPPPPPPPPP.",
                ".PPPPPPPPP..",
                "..PPPPPPP...",
                "...PPPPP....",
                "....PPP.....",
                ".....P......",
            ],
            colors: ["P": "#E0414F", "H": "#F7A1A8"]
        ),
        PixelSprite(
            id: "star", name: "Star",
            keywords: ["star", "starfish"],
            rows: [
                ".....P.....",
                "....PPP....",
                "....PPP....",
                "PPPPPPPPPPP",
                ".PPPPPPPPP.",
                "..PPPPPPP..",
                "..PPPPPPP..",
                ".PPPP.PPPP.",
                ".PPP...PPP.",
                "PP.......PP",
            ],
            colors: ["P": "#F5C542"]
        ),
        PixelSprite(
            id: "cat", name: "Cat",
            keywords: ["cat", "kitten", "kitty"],
            rows: [
                ".P.......P..",
                ".PP.....PP..",
                ".PPPPPPPPP..",
                ".PEPPPPPEP..",
                ".PPPPNPPPP..",
                "..PPPPPPP...",
                "..PPPPPPP.T.",
                ".PPPPPPPPPT.",
                ".PPPPPPPPP..",
                ".PP.PP.PP...",
            ],
            colors: ["P": "#3A3A44", "E": "#8BE04E", "N": "#F29CB0", "T": "#3A3A44"]
        ),
        PixelSprite(
            id: "dog", name: "Dog",
            keywords: ["dog", "puppy", "pup"],
            rows: [
                ".EE....EE...",
                "EEPPPPPPEE..",
                "EPPPPPPPPE..",
                ".PKPPPPKP...",
                ".PPPPPPPP...",
                ".PPPNNPPP...",
                "..PPPPPP..T.",
                ".PPPPPPPPPT.",
                ".PPPPPPPPP..",
                ".PP.PP.PP...",
            ],
            colors: ["P": "#C68B59", "E": "#7A5230", "K": "#1E1E24", "N": "#1E1E24", "T": "#7A5230"]
        ),
        PixelSprite(
            id: "fish", name: "Fish",
            keywords: ["fish", "goldfish", "salmon"],
            rows: [
                "....PPPP.....",
                "..PPPPPPPP..T",
                ".PPKPPPPPPPTT",
                "PPPPPPPPPPPPT",
                ".PPPPPPPPPPTT",
                "..PPPPPPPP..T",
                "....PPPP.....",
            ],
            colors: ["P": "#F28C28", "K": "#1E1E24", "T": "#E06A1B"]
        ),
        PixelSprite(
            id: "flower", name: "Flower",
            keywords: ["flower", "rose", "daisy", "tulip", "blossom"],
            rows: [
                "...PP.PP....",
                "..PPPPPPP...",
                ".PPPCCCPPP..",
                "..PPCCCPP...",
                ".PPPCCCPPP..",
                "..PPPPPPP...",
                "...PP.PP....",
                ".....S......",
                ".LL..S..LL..",
                "..LLLSLLL...",
                ".....S......",
            ],
            colors: ["P": "#EC6FA9", "C": "#F5C542", "S": "#3E8E41", "L": "#5BB55F"]
        ),
        PixelSprite(
            id: "tree", name: "Tree",
            keywords: ["tree", "forest", "oak", "pine"],
            rows: [
                "....PPPP....",
                "..PPPPPPPP..",
                ".PPPPPPPPPP.",
                "PPPPPPPPPPPP",
                "PPPPPPPPPPPP",
                ".PPPPPPPPPP.",
                "..PPPPPPPP..",
                ".....TT.....",
                ".....TT.....",
                ".....TT.....",
                "...TTTTTT...",
            ],
            colors: ["P": "#3E9B4F", "T": "#7A5230"]
        ),
        PixelSprite(
            id: "house", name: "House",
            keywords: ["house", "home", "cabin", "building"],
            rows: [
                ".....RR.....",
                "....RRRR....",
                "...RRRRRR...",
                "..RRRRRRRR..",
                ".RRRRRRRRRR.",
                "..PPPPPPPP..",
                "..PWWPPWWP..",
                "..PWWPPWWP..",
                "..PPPDDPPP..",
                "..PPPDDPPP..",
            ],
            colors: ["P": "#E8D8B0", "R": "#B23A32", "W": "#7FC8F8", "D": "#7A5230"]
        ),
        PixelSprite(
            id: "mushroom", name: "Mushroom",
            keywords: ["mushroom", "toadstool", "fungus"],
            rows: [
                "...PPPPPP...",
                ".PPWPPPPWPP.",
                "PPWWPPPPWWPP",
                "PPPPPWWPPPPP",
                "PPPPPWWPPPPP",
                ".PPPPPPPPPP.",
                "....SSSS....",
                "....SSSS....",
                "....SSSS....",
            ],
            colors: ["P": "#C8453C", "W": "#FFF4E0", "S": "#EBDDC2"]
        ),
        PixelSprite(
            id: "sun", name: "Sun",
            keywords: ["sun", "sunshine", "sunny"],
            rows: [
                ".....R.....",
                ".R...R...R.",
                "..R.PPP.R..",
                "...PPPPP...",
                "RRPPPPPPPRR",
                "...PPPPP...",
                "..R.PPP.R..",
                ".R...R...R.",
                ".....R.....",
            ],
            colors: ["P": "#F7C548", "R": "#F29A2E"]
        ),
        PixelSprite(
            id: "moon", name: "Moon",
            keywords: ["moon", "crescent", "night"],
            rows: [
                "...PPPP....",
                "..PPPP.....",
                ".PPPP......",
                ".PPP.......",
                "PPPP.......",
                "PPPP.......",
                ".PPP.......",
                ".PPPP......",
                "..PPPP.....",
                "...PPPP....",
            ],
            colors: ["P": "#F0E2A0"]
        ),
        PixelSprite(
            id: "ghost", name: "Ghost",
            keywords: ["ghost", "spirit", "spooky", "boo"],
            rows: [
                "...PPPPP...",
                "..PPPPPPP..",
                ".PPPPPPPPP.",
                ".PPKPPPKPP.",
                ".PPKPPPKPP.",
                ".PPPPPPPPP.",
                ".PPPPPPPPP.",
                ".PPPPPPPPP.",
                ".PP.PPP.PP.",
                ".P...P...P.",
            ],
            colors: ["P": "#F2F2F7", "K": "#2B2B36"]
        ),
        PixelSprite(
            id: "rocket", name: "Rocket",
            keywords: ["rocket", "spaceship", "ship", "space"],
            rows: [
                ".....P.....",
                "....PPP....",
                "....PPP....",
                "...PPWPP...",
                "...PPWPP...",
                "...PPPPP...",
                "..FPPPPPF..",
                ".FFPPPPPFF.",
                ".F..OOO..F.",
                ".....O.....",
            ],
            colors: ["P": "#E6E9EF", "W": "#5AB2F0", "F": "#D9483B", "O": "#F59E2B"]
        ),
        PixelSprite(
            id: "car", name: "Car",
            keywords: ["car", "truck", "auto", "vehicle"],
            rows: [
                "....PPPPP....",
                "...PWWPWWP...",
                "..PPWWPWWPP..",
                "PPPPPPPPPPPPP",
                "PPPPPPPPPPPPP",
                "PPKKPPPPPKKPP",
                "..KK.....KK..",
            ],
            colors: ["P": "#3478F6", "W": "#BFE3FF", "K": "#22222A"]
        ),
        PixelSprite(
            id: "boat", name: "Boat",
            keywords: ["boat", "sailboat", "sail", "yacht"],
            rows: [
                ".....M......",
                ".....MS.....",
                ".....MSS....",
                ".....MSSS...",
                ".....MSSSS..",
                ".....M......",
                "PPPPPPPPPPPP",
                ".PPPPPPPPPP.",
                "..PPPPPPPP..",
                "WWWWWWWWWWWW",
            ],
            colors: ["P": "#B5562F", "M": "#5D4126", "S": "#F5F1E6", "W": "#3C8DD9"]
        ),
        PixelSprite(
            id: "mountain", name: "Mountain",
            keywords: ["mountain", "hill", "peak", "volcano", "landscape"],
            rows: [
                "......S.......",
                ".....SSS......",
                "....SSPPP.....",
                "...PPPPPPP..P.",
                "..PPPPPPPPPPPP",
                ".PPPPPPPPPPPPP",
                "PPPPPPPPPPPPPP",
                "GGGGGGGGGGGGGG",
            ],
            colors: ["P": "#6E7B8F", "S": "#F4F6FA", "G": "#4E9F4E"]
        ),
        PixelSprite(
            id: "bird", name: "Bird",
            keywords: ["bird", "chick", "duck", "robin"],
            rows: [
                "...PPPP.....",
                "..PPKPPP....",
                "..PPPPPPB...",
                "...PPPP.....",
                ".PPPPPPPP...",
                "PPWWWPPPPP..",
                "PPWWWWPPPPPP",
                ".PPPPPPPPP..",
                "...F..F.....",
            ],
            colors: ["P": "#4DA3E8", "K": "#1E1E24", "B": "#F5A623", "W": "#BFE3FF", "F": "#F5A623"]
        ),
        PixelSprite(
            id: "butterfly", name: "Butterfly",
            keywords: ["butterfly", "moth", "insect", "bug"],
            rows: [
                "PP...A...PP.",
                "PPP..B..PPP.",
                "PSPP.B.PPSP.",
                "PPPPPBPPPPP.",
                ".PPPPBPPPP..",
                "..PP.B.PP...",
                ".PPP.B.PPP..",
                ".PP..B..PP..",
            ],
            colors: ["P": "#9B6BE0", "S": "#F5C542", "B": "#2B2B36", "A": "#2B2B36"]
        ),
        PixelSprite(
            id: "smiley", name: "Smiley Face",
            keywords: ["smiley", "smile", "face", "happy", "emoji"],
            rows: [
                "...PPPPP...",
                ".PPPPPPPPP.",
                ".PPKPPPKPP.",
                "PPPKPPPKPPP",
                "PPPPPPPPPPP",
                "PKPPPPPPPKP",
                "PPKPPPPPKPP",
                ".PPKKKKKPP.",
                ".PPPPPPPPP.",
                "...PPPPP...",
            ],
            colors: ["P": "#F7D04A", "K": "#3A2A1A"]
        ),
        PixelSprite(
            id: "icecream", name: "Ice Cream",
            keywords: ["icecream", "ice", "cone", "gelato", "dessert"],
            rows: [
                "...PPPP....",
                "..PPPPPP...",
                ".PPRPPPPP..",
                ".PPPPPPRP..",
                "..PPPPPP...",
                "..CCCCCC...",
                "...CCCC....",
                "...CCCC....",
                "....CC.....",
                "....CC.....",
            ],
            colors: ["P": "#F6A6C8", "R": "#D9483B", "C": "#D9A25F"]
        ),
        PixelSprite(
            id: "umbrella", name: "Umbrella",
            keywords: ["umbrella", "parasol", "rain"],
            rows: [
                ".....H......",
                "...PPPPP....",
                ".PPPPPPPPP..",
                "PPPPPPPPPPP.",
                "P..P.H.P..P.",
                ".....H......",
                ".....H......",
                ".....H......",
                "...H.H......",
                "....H.......",
            ],
            colors: ["P": "#7C5CE0", "H": "#4A4A55"]
        ),
        PixelSprite(
            id: "cherry", name: "Cherries",
            keywords: ["cherry", "cherries", "berry"],
            rows: [
                "......LL....",
                ".....SLL....",
                "....S..S....",
                "...S....S...",
                "..S......S..",
                ".PPP....PPP.",
                "PPHPP..PPHPP",
                "PPPPP..PPPPP",
                ".PPP....PPP.",
            ],
            colors: ["P": "#C2223B", "H": "#F28B82", "S": "#4E7A2E", "L": "#5BB55F"]
        ),
    ]

    static func sprite(id: String) -> PixelSprite? { all.first { $0.id == id } }
}

/// Picks a sprite and an optional main color from a short description.
nonisolated struct TextSpriteMatcher: Sendable {
    struct Match: Equatable, Sendable {
        let spriteID: String
        let primaryColor: LevelColor?
        let colorName: String?
        /// The prompt word that chose the sprite, or nil for a fallback.
        let matchedWord: String?
    }

    static let colorWords: [String: String] = [
        "red": "#D93A3A", "crimson": "#B0213A", "pink": "#EC6FA9", "rose": "#E8738F",
        "orange": "#F28C28", "yellow": "#F4D03F", "gold": "#E0B43A", "golden": "#E0B43A",
        "green": "#3E9B4F", "lime": "#8BD346", "teal": "#2BA59B", "cyan": "#38C6E0",
        "blue": "#3478F6", "navy": "#24407A", "purple": "#8A5CD6", "violet": "#8A5CD6",
        "brown": "#8A5A34", "black": "#2B2B33", "white": "#F2F2F7", "gray": "#8E8E99",
        "grey": "#8E8E99", "silver": "#C3C7CF",
    ]

    /// Words people use for the same subjects as the sprites, beyond the
    /// sprites' own keywords.
    static let synonyms: [String: String] = [
        "kitties": "cat", "cats": "cat", "dogs": "dog", "lion": "cat", "tiger": "cat",
        "wolf": "dog", "fox": "dog", "shark": "fish", "whale": "fish", "dolphin": "fish",
        "flowers": "flower", "sunflower": "flower", "plant": "flower", "bananas": "banana",
        "apples": "apple", "pear": "apple", "peach": "apple", "tomato": "apple",
        "castle": "house", "cottage": "house", "church": "house", "trees": "tree",
        "cloud": "ghost", "skull": "ghost", "plane": "rocket", "airplane": "rocket",
        "bus": "car", "train": "car", "ocean": "boat", "sea": "boat", "lake": "boat",
        "eagle": "bird", "parrot": "bird", "owl": "bird", "penguin": "bird",
        "sundae": "icecream", "cake": "icecream", "cupcake": "icecream",
        "strawberry": "cherry", "grape": "cherry", "grapes": "cherry",
    ]

    func match(_ prompt: String, variation: Int = 0) -> Match {
        let words = prompt.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        if let preset = Self.explicitPresetMatch(words) { return preset }
        var colorName: String?
        var spriteID: String?
        var matchedWord: String?
        let hasSpecificSubject = words.contains { word in
            word != "orange" && word != "fruit" && Self.spriteID(for: word) != nil
        }
        for (index, word) in words.enumerated() {
            // "ice cream" is two words.
            if word == "ice", index + 1 < words.count, words[index + 1] == "cream", spriteID == nil {
                spriteID = "icecream"; matchedWord = "ice cream"; continue
            }
            if word == "orange" && hasSpecificSubject {
                if colorName == nil { colorName = word }
                continue
            }
            if spriteID == nil, let id = Self.spriteID(for: word) {
                spriteID = id
                matchedWord = word
                continue
            }
            if colorName == nil, Self.colorWords[word] != nil {
                colorName = word
            }
        }
        let fallback = SpriteLibrary.all[abs(variation) % SpriteLibrary.all.count].id
        return Match(
            spriteID: spriteID ?? fallback,
            primaryColor: colorName.flatMap { Self.colorWords[$0] }.map(LevelColor.init(hex:)),
            colorName: colorName,
            matchedWord: matchedWord
        )
    }

    static func unsupportedModifiers(in prompt: String) -> [String] {
        let words = prompt.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let knownUnsupported = Set(["rotten"])
        return words.filter { knownUnsupported.contains($0) }
    }

    static func hasNumericReference(in prompt: String) -> Bool {
        let words = prompt.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        return words.contains { token in token.allSatisfy { $0.isNumber } }
    }

    private static func explicitPresetMatch(_ words: [String]) -> Match? {
        guard let picture = words.firstIndex(of: "picture"),
              picture + 2 < words.count,
              words[picture + 1] == "number",
              let number = Int(words[picture + 2]),
              (1...SpriteLibrary.all.count).contains(number) else { return nil }
        let colorName = words.first(where: { colorWords[$0] != nil })
        return Match(
            spriteID: SpriteLibrary.all[number - 1].id,
            primaryColor: colorName.flatMap { colorWords[$0] }.map(LevelColor.init(hex:)),
            colorName: colorName,
            matchedWord: "picture number \(number)"
        )
    }

    static func spriteID(for word: String) -> String? {
        if let sprite = SpriteLibrary.all.first(where: { $0.keywords.contains(word) }) { return sprite.id }
        if let id = synonyms[word] { return id }
        // Simple plural: "stars" → "star".
        if word.hasSuffix("s"), word.count > 3 {
            let singular = String(word.dropLast())
            if let sprite = SpriteLibrary.all.first(where: { $0.keywords.contains(singular) }) { return sprite.id }
        }
        return nil
    }
}
