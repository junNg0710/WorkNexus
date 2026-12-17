import Foundation

/// Leaves out the pets that depict a politician or a head of state: of the catalogue, and of those installed on this Mac
/// (which stay on disk, unlisted and unused). The catalogue is made by its community and has no label for them, so a pet
/// is judged by its words: its id, name, description, tags and its creator's handle
/// are looked through for a politician's name (`PoliticalTerms.names`, `.cjk`) or for a word that says it is one
/// (`.words`: "president", "politician", 主席...). It can miss a pet whose words say nothing. Not in the Flutter app.
public struct HidePoliticalPets: Sendable {
    public init() {}

    public func callAsFunction(_ pets: [CatalogPet]) -> [CatalogPet] { pets.filter { !hides($0) } }

    public func hides(_ pet: CatalogPet) -> Bool {
        hides(id: pet.id, name: pet.displayName, description: pet.description, tags: pet.tags, owner: pet.ownerHandle)
    }

    /// An installed pet keeps the words of its catalogue entry, but for the tags.
    public func hides(_ pet: InstalledPet) -> Bool {
        hides(id: pet.id, name: pet.displayName, description: pet.description, owner: pet.ownerHandle ?? "")
    }

    /// - Parameter owner: the creator's handle, looked through for names only: a handle is not a description.
    public func hides(id: String, name: String, description: String = "", tags: [String] = [], owner: String = "") -> Bool {
        if PoliticalTerms.ids.contains(id) { return true }
        let labels = [id, name] + tags
        let raw = (labels + [description, owner]).joined(separator: "\n")
        if PoliticalTerms.cjk.contains(where: raw.contains) { return true }

        let said = Self.spaced(Self.withoutHarmless(Self.words((labels + [description]).joined(separator: " "))))
        if PoliticalTerms.spacedNames.contains(where: said.contains) || PoliticalTerms.spacedWords.contains(where: said.contains) { return true }
        if PoliticalTerms.spacedNames.contains(where: Self.spaced(Self.words(owner)).contains) { return true }

        // A name written as one word (`maozedong618`, `laichingte`): only in the short fields, where it cannot be an accident.
        let joined = (labels + [owner]).map { Self.words($0).replacingOccurrences(of: " ", with: "") }
        return PoliticalTerms.joinedNames.contains { name in joined.contains { $0.contains(name) } }
    }

    /// Lower case, accents dropped, everything that is not a letter or a digit a single space: `Xi-Jinping` → `xi jinping`.
    static func words(_ text: String) -> String {
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: "đ", with: "d")
        let kept = folded.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? Character($0) : " " }
        return String(kept).split(separator: " ").joined(separator: " ")
    }

    /// A space on each side, so a search for ` trump ` finds the word and not `trumpet`.
    static func spaced(_ words: String) -> String { " \(words) " }

    /// "The club's president" is no politician.
    private static func withoutHarmless(_ words: String) -> String {
        PoliticalTerms.harmless.reduce(words) { $0.replacingOccurrences(of: $1, with: " ") }
    }
}

/// The words `HidePoliticalPets` looks for. Names are written in lower case without accents, words apart.
enum PoliticalTerms {
    /// Names matched as whole words. One-word entries are only those that are nobody else's name and no common word
    /// (so no `mao`, `xi`, `kim`, `abe`, `lula`, `bush`: those are cats, sounds and plants in the catalogue).
    static let names: [String] = [
        // China, Taiwan
        "xi jinping", "mao zedong", "mao tse tung", "chairman mao", "deng xiaoping", "jiang zemin", "hu jintao", "li keqiang",
        "li qiang", "wen jiabao", "zhou enlai", "zhu rongji", "liu shaoqi", "lin biao", "chiang kai shek", "sun yat sen",
        "tsai ing wen", "lai ching te", "william lai", "ma ying jeou", "han kuo yu", "ko wen je",
        // United States
        "trump", "donald trump", "biden", "joe biden", "obama", "kamala harris", "hillary clinton", "bill clinton",
        "george bush", "george w bush", "ronald reagan", "richard nixon", "jd vance", "mike pence", "bernie sanders",
        "nancy pelosi", "desantis", "ocasio cortez", "abraham lincoln", "george washington", "john f kennedy", "roosevelt",
        "tronald",
        // Russia, Ukraine, Europe
        "putin", "medvedev", "zelensky", "zelenskyy", "lukashenko", "stalin", "lenin", "gorbachev", "yeltsin", "hitler",
        "mussolini", "macron", "marine le pen", "merkel", "olaf scholz", "friedrich merz", "boris johnson", "rishi sunak",
        "keir starmer", "margaret thatcher", "churchill", "tony blair", "nigel farage", "viktor orban", "giorgia meloni",
        "berlusconi", "pedro sanchez", "erdogan", "karadzic", "milosevic",
        // Reigning houses: a head of state all the same.
        "king charles iii", "queen elizabeth", "king harald", "king felipe", "princess kako", "emperor naruhito",
        // Asia, Pacific
        "kim jong un", "kim jong il", "kim il sung", "moon jae in", "yoon suk yeol", "lee jae myung", "jae myung lee", "park geun hye",
        "kimlet",
        "shinzo abe", "kishida", "ishiba", "takaichi", "narendra modi", "modi", "modiji", "mudiji", "imran khan", "duterte", "bongbong marcos",
        "ferdinand marcos", "jokowi", "joko widodo", "prabowo", "lee kuan yew", "lee hsien loong", "mahathir", "anwar ibrahim",
        "mahinda rajapaksa", "sajith premadasa", "ranil wickremesinghe",
        "thaksin", "hun sen", "ho chi minh", "bac ho", "nguyen phu trong", "vo nguyen giap", "pham minh chinh", "aung san suu kyi",
        // Middle East, Africa, Americas
        "netanyahu", "khamenei", "khomeini", "saddam hussein", "gaddafi", "bashar al assad", "bin salman", "bin laden",
        "nelson mandela", "justin trudeau", "bolsonaro", "lula da silva", "javier milei", "milei",
        "nicolas maduro", "hugo chavez", "fidel castro", "che guevara", "evo morales", "nayib bukele", "sheinbaum",
        "abilio brunini",
    ]

    /// Names and titles in Chinese, Japanese and Korean, found anywhere in the text.
    static let cjk: [String] = [
        "习近平", "習近平", "毛泽东", "毛澤東", "毛主席", "邓小平", "鄧小平", "江泽民", "江澤民", "胡锦涛", "胡錦濤", "李克强",
        "李克強", "温家宝", "溫家寶", "周恩来", "周恩來", "朱镕基", "刘少奇", "劉少奇", "蒋介石", "蔣介石", "孙中山", "孫中山",
        "蔡英文", "赖清德", "賴清德", "马英九", "馬英九", "韩国瑜", "韓國瑜", "柯文哲",
        "特朗普", "川普", "拜登", "奥巴马", "歐巴馬", "希拉里", "普京", "普丁", "泽连斯基", "澤倫斯基", "斯大林", "史達林", "列宁",
        "列寧", "希特勒", "墨索里尼", "马克龙", "馬克宏", "默克尔", "梅克爾", "丘吉尔", "邱吉爾", "金正恩", "金正日", "金日成",
        "文在寅", "尹锡悦", "尹錫悅", "安倍晋三", "安倍晉三", "岸田文雄", "石破茂", "高市早苗", "莫迪", "杜特尔特", "胡志明",
        "卡斯特罗", "卡斯楚", "内塔尼亚胡", "哈梅内伊", "萨达姆", "卡扎菲", "トランプ", "プーチン", "毛沢東",
        "시진핑", "마오쩌둥", "트럼프", "푸틴", "김정은",
        // Titles and what the catalogue calls such a pet when it names nobody.
        "国家主席", "國家主席", "总书记", "總書記", "总统", "總統", "大統領", "首相", "总理", "總理", "领导人", "領導人", "政治家",
        "政客", "大人物", "伟人", "偉人", "独裁者", "獨裁者",
    ]

    /// Words that say the pet is a politician, matched as whole words.
    static let words: [String] = [
        "president", "presidential", "prime minister", "politician", "politicians", "political", "politics", "dictator",
        "head of state", "statesman", "world leader", "supreme leader", "paramount leader", "party leader", "leader inspired",
        "communist party", "general secretary", "chancellor of germany", "tong bi thu", "chu tich nuoc", "thu tuong",
        "chinh tri gia",
    ]

    /// Pets of the catalogue found by looking at them (2026-12): made from a politician's portrait, with words that name
    /// nobody. The catalogue keeps growing, so this list only covers what was there on that day.
    static let ids: Set<String> = ["mini-sajith", "mini-rani", "mini-mahi"]

    /// Uses of those words that are not about a state.
    static let harmless: [String] = [
        "club president", "class president", "student council president", "council president", "company president",
        "vice president of engineering", "office politics",
    ]

    static let spacedNames = names.map { " \($0) " }
    static let spacedWords = words.map { " \($0) " }
    /// Names of two words or more, written as one: long enough (eight letters) not to be found by accident.
    static let joinedNames = names.filter { $0.contains(" ") }.map { $0.replacingOccurrences(of: " ", with: "") }.filter { $0.count >= 8 }
}
