import Foundation

// What she says in one go, sorted into deadlines the way her sheet writes them: a subject with lecture, RLE or lab,
// a type, a description, a priority, a status, a date, a time and a note. Everything here is plain rules over text,
// so it works without a connection and each rule can be checked without a microphone.
struct Ramble: Equatable {
    var works: [Work] = []
    // Of these she only said that the date has changed
    var moved: Set<UUID> = []
    // Sentences that gave no deadline, so nothing she said goes missing quietly
    var left: [String] = []
    // She said that this was all
    var ended = false
    // Her words with their spelling put right, the way they are shown to her
    var words = ""
    var changed: [Work] = [], erased: Set<UUID> = [], now: UUID?, told = "", asks = "", pending = "", orders = 0, adds = false, lessons: [Vocabulary.Lesson] = []
    // For each of the works a number that stays the same from reading to reading, whatever was deleted in between
    var numbers: [Int] = []
}

// Hand holds the new deadlines as she left them by hand, and gone those she threw away, both by their number. Marked are those on the list that wait to be deleted.
func ramble(_ text: String, today: Date, terms: [Term] = Term.standard, list: [Work] = [], planner: [Work] = [], open: Bool = false, hand: [Int: Work] = [:], gone: Set<Int> = [], marked: Set<UUID> = []) -> Ramble {
    var r = Ramble(), all = Hearing.tidy(text)
    // "For health assessment RLE. We have": the stop ends a sentence and is not one of "R.L.E."
    all = Pattern.swap("\\b(RLE|RDR|LEC)\\.(?=\\s+(?-i:[A-Z]))", "$1 .", in: all); all = Pattern.swap(" \\.(?= )", ".", in: Hearing.mend(all, terms))
    // No sentence begins with a small "on": "Pcom. on Tuesday"
    all = Pattern.swap("(?<=\\p{L})\\.(?= (?-i:on|in|at|by|due|is) )", "", in: all)
    r.words = all
    // "That's all, add them" and "add them, that's all"
    func ends(_ p: String) -> Bool { guard let m = Pattern.find("(?:^|[.,!?;]|\\band|\\bso)\\s*\(p)[.!?, ]*$", in: all) else { return false }; all = String(all[..<m.at.lowerBound]); return true }
    r.ended = ends(Hearing.ending); r.adds = ends(Orders.adding); if r.adds, !r.ended { r.ended = ends(Hearing.ending) }
    var orders = Orders(Sorter(today: today, terms: terms), Hearing.sentences(all), list, planner, open, hand, gone, marked); orders.read(); orders.write(&r); return r
}

// The words around the ones that matter. She speaks English with some Filipino in it.
enum Speech {
    static let weekday = Hearing.weekday
    static let filler = "okay|ok|okey|so|um+|uh+|uhm+|hm+|erm|ah|eh|ay|well|alright|all right|anyway|oh|yeah|yes|yep|like|basically|let'?s see|let me see|let me think|let me check|what (?:else )?do i have(?: to do)?|what else|hello|hi|hey|ano|yung|'yung|iyong|ung|kasi|parang|bale|then|next(?! (?:week|month|day|\(weekday)))|plus|and|but|because|also|tapos|saka|tsaka|at saka|pati|first of all|firstly|secondly|lastly|finally|i think|i guess|maybe|of course|for sure|by the way|again|naman|po|now|the thing is|i know|you know|for me|for us|which|where|wherein|who|\(told)"
    static let told = "(?:(?:today|yesterday|earlier(?: today)?|this morning|kanina) )?(?:(?:our|my|the) )?(?:ma'?am|sir|miss|she|he|they|prof(?:essor)?|teacher|instructor|ci)(?: [A-Z][a-z]+)? (?:also |just )*(?:said|says|told (?:us|me)|mentioned|announced|reminded (?:us|me))(?: that)?|(?:we|i) (?:were|was|are|am) (?:told|asked|required)|(?:we|i)'?re (?:told|asked|required)"
    static let lead = "there(?:'s| is| are|'re| was| will be|'ll be)|(?:i|we)(?:'ll| will| also| still)* (?:have|got|had)(?: got)?(?! to\\b)|(?:i|we)'ve(?: also)?(?: got)?(?! to\\b)|(?:i'm|we're|we are|i am) (?:having|going to have)|may|mayroon|meron|mayro'n|kami|tayo|akong|ako|kaming|tayong|it'?s|it is|it will be|that'?s|this is|these are|they'?re|they are|my deadlines are|(?:the |our |my )?(?:deadlines?|due dates?)(?: is| are| for| of| ng| sa)*(?: the)?|what i have(?: is| are)?"
    // "My tasks for today are"
    static let announce = "(?:here(?:'s| are| is) |these are )?(?:my |the |our |some |a few |\\d+ |two |three |four |five )*(?:following|things|deadlines|(?<=[\\doeyr] )(?:requirements|submissions|outputs)|tasks?|to-?dos?|to do list|things to do|plans?|agenda|schedule|reminders)(?:[\\s\(Sorter.gap)]+(?:for|are|is|include|includes))*[\\s\(Sorter.gap)]*"
    static let must = "(?:i|we|you)?(?:'ll| will|'re|'m| am| are)?(?: also| still| really| just| then)*(?: ?(?:need|have|got|ought|supposed|going|want|has))(?: also)? to|(?:i|we) (?:also |still |really |just )*(?:must|should|gotta|need)|gotta|gonna|(?:please )?don'?t forget(?: to| about)?|(?:please )?remember(?: to)?|remind me(?: to| about| of)?|(?:just )?(?:a |set a |put a )?reminder(?: to| for| about| that)?|make sure(?: to| that| i| we)*|kailangan(?: ko| kong| namin| naming| nating| natin| mag)?|need(?: ko| kong| namin)?(?: to)?|dapat|to|(?:(?:can|could|would|will) you )?(?:please )?(?:add|put|note|list|write down)(?: down| in)?(?= (?:an?|another|the|my|our|one|that|\(deed))\\b)"
    static let article = "an?|the(?: other)?|other|my|our|some|another|one more|one|his|her|their|this|that|these|those|ma'am'?s?|sir'?s?"
    // Handing something in is what a deadline is for, so these say nothing new
    static let hand = "submit(?:ting)?|pass(?:ing)?(?: in| on| up)?|turn(?:ing)? in|hand(?:ing)? in|finish(?:ing)?(?: up)?|complete|accomplish|do|doing|take(?! home)|answer|give|ipasa|gawin|tapusin|mag-?pasa(?: ng)?|mag-?submit(?: ng)?"
    static let making = "make|create|write|prepare|work on|start(?: on| with)?"
    static let ready = "(?:study(?:ing)?|review(?:ing)?|prepare|preparing|read up|cram|practice|ready|get ready|mag-?review|mag-?aral)(?: up)?(?: for| para sa)"
    // Something to do with a thing that is not itself what is handed in: printing a case study is not writing it
    static let chore = "buy|purchase|order|print|pay|send|email|message|text|call|ask|sign|borrow|scan|photocopy|return|claim|pick up|charge|wash|iron|pack|bili|bumili|bayaran|magbayad|mag-?print"
    static let deed = "\(chore)|read|watch|record|film|get|memorize|attend|register|enroll|research|draft|edit|upload|download|clean|review|study|practice|rehearse"
    static let tail = "is|are|was|will be|would be|be|due|and|or|the|an?|on|in|for|at|by|of|to|with|from|about|before|after|this|next|sa|ng|na|pa|po|din|rin|naman|also|too|as well|again|already|instead|only|kasi|ha|kami|tayo|ako|daw|raw|yata|which|that|that'?s|it'?s|then|so|i think|scheduled|happening|class|subject|because|but|just"
    // How it has to look or where it is handed in, which her sheet keeps among the notes
    static let looks = "\\d+[- ]items?|font size \\w+|multiple choice|essay type|identification|true or false|by station|(?:(?:minimum|maximum|at least|at most)(?: of)? )?\\d+(?:-\\d+)?[- ](?:pages?|words?|minutes?|hours?)(?: long| minimum| maximum| each)?|printed|handwritten|typewritten|encoded|online|face to face|by (?:group|pair)s?|individual|group work|[\\d,]+ pesos?(?: each)?|open notes?|closed notes?|on moodle|moodle|in the drive|graded|(?:already )?(?:late|overdue)|\\d+ (?:percent|%|points?)(?: of (?:our|the|my) (?:final )?grades?)?"
    static let chapter = "chapters?|modules?|units?|lessons?|topics?|exercises?|pages?|p\\.|parts?|sections?"
    // Before a day: "due on", "is moved to"
    static let on = "(?:(?:(?:that|this) one(?:'?s)?|which|that|that'?s|it'?s|they(?:'re| are| were)|is|are|was|still|due|deadline|until|till|on|by|before|for|this|coming|sa|ngayong|darating na|set(?= (?:for|on|to))|scheduled|happening|now|to|going to be|(?:it )?will be|it'?ll be|\(changed)) )*"
    static let changed = "(?:got |been |has been )*(?:moved|rescheduled|resched|postponed|pushed(?: back)?|changed)"
    static let no = "no(?! rush| hurry)|wait|or(?: maybe)?|actually|sorry|oops|i mean|i meant|make (?:that|it)|or rather|rather|correction|hindi pala|ay hindi(?: pala)?|hindi"
    static let mood = "(?:i'?m|i am) (?!done|having|going|supposed|started|(?:still )?not (?:yet )?(?:done|finished)|(?:in |part of )?group|in charge|assigned|given|the )|i (?:still |really |just |also )*(?:feel|hate|love|like|hope|wish|can'?t|don'?t|was)|it'?s been|wish me|help"
    static let nothing = "nothing (?:for|in|due|new)|(?:we|i|there) (?:don'?t|do not|won'?t|will not) (?:have|be)|(?:i'?m |we'?re )?not (?:yet )?sure(?: yet)?|no (?:date|deadline|idea|details?)(?: yet)?|no (?:quiz(?:zes)?|class(?:es)?|exams?|tests?|homeworks?|assignments?|deadlines?|reports?)|cancell?ed|called off|no longer|already (?:done|finished|submitted|passed|took|taken)|(?:i'm|we're) (?:already )?done with|(?:i|we)(?:'ve)? (?:already |just )*(?:finished|submitted|passed)|tapos na|(?:there'?s|there is|there are|there'll be|there will be|we have|i have|we don'?t have|i don'?t have|wala kaming|wala akong) (?:no|nothing|any)|walang?"
}

// Goes through what she said piece by piece and keeps the deadlines it has found so far
struct Sorter {
    let today: Date, terms: [Term]
    var made: [Made] = [], left: [String] = []
    // The subject she is talking about, until she names another
    private var about: Course?, part = ""
    // Monday of the week she is talking about, once she has said "next week" or named a day of it
    private var week: Date?
    // A day said as a sentence of its own, which is for the sentences after it
    private var heading: Piece?
    // The sentence before this one was only a subject: "Health econ."
    private var titled = false
    // It announced several without a name, which may follow: "Midterm exams start on the 25th. Funda is on Monday"
    private var announced: (model: Piece, at: Int)?, first = 0
    var turn = 0, said = Said()
    // Thread-safe compiled subject table cached per [Term]
    private final class SubjectTable: @unchecked Sendable {
        struct Entry {
            let name: String, lower: String, escaped: String, subject: Subject, termID: Int
            let isWord: Bool, inlinePat: String, takePat: String
        }
        struct LastTermSubject { let name: String, termID: Int, lowerWords: [String], lowerName: String }
        let one: String, several: String, severalWords: String, oneWords: String
        let multiWordWords: String?
        let byTermReversed: [[Entry]]
        let lastTermSubjects: [LastTermSubject]
        let isTypedPattern: String, isPlainPattern: String
        let subjectMarkPattern: String, anewPrefixPattern: String

        private static let lock = NSLock()
        private static var cache: [([Term], SubjectTable)] = []
        private static let maxCached = 8

        static func get(_ terms: [Term]) -> SubjectTable {
            lock.lock()
            if let hit = cache.first(where: { $0.0 == terms }) {
                lock.unlock()
                return hit.1
            }
            lock.unlock()
            let built = SubjectTable(terms)
            lock.lock()
            if !cache.contains(where: { $0.0 == terms }) {
                cache.append((terms, built))
                if cache.count > maxCached { cache.removeFirst(cache.count - maxCached) }
            }
            lock.unlock()
            return built
        }

        private init(_ terms: [Term]) {
            let names = terms.flatMap(\.subjects).flatMap { [$0.name] + $0.short }.sorted { $0.count > $1.count }
            one = names.isEmpty ? "$^" : "(?:\(Pattern.any(names)))(?: (?:lecture|lec|rle|laboratory|lab)\\b)?"
            several = "(?:both )?\(one)(?:\\s*,\\s+\(Sorter.near)\(one))*\\s*,?\\s+(?:and|tsaka|saka|at saka|pati)\\s+\(Sorter.near)\(one)"
            oneWords = Pattern.words(one)
            severalWords = Pattern.words(several)
            let multi = terms.flatMap(\.subjects).map(\.name).filter { $0.contains(" ") || $0.contains(",") }
            multiWordWords = multi.isEmpty ? nil : Pattern.words(Pattern.any(multi))
            byTermReversed = terms.reversed().map { t in
                t.subjects.flatMap { s in ([s.name] + s.short).map { ($0, s) } }.sorted { $0.0.count > $1.0.count }.map { (n, s) in
                    let esc = NSRegularExpression.escapedPattern(for: n)
                    let inlinePat = "(?<=[\\p{L}\(Sorter.gap)]\\s{1,3})(?:((?:for|about|from|of) (?:the |our |my )?)\(esc)(?= (?:\(Kind.any))\\b)|((?:for|about|from|of) (?:the |our |my ))\(esc)(?= (?!(?:class|subject|course|lec|lecture|rle|lab|laboratory|\(Speech.tail))\\b)\\p{L}))"
                    let takePat = Pattern.words("\(Sorter.near)\(esc)(?:'s)?(?: (?:class|subject|course|thing|stuff))?")
                    return Entry(name: n, lower: n.lowercased(), escaped: esc, subject: s, termID: t.id, isWord: Hearing.words.contains(n.lowercased()), inlinePat: inlinePat, takePat: takePat)
                }
            }
            lastTermSubjects = terms.last.map { t in
                t.subjects.map { s in
                    let low = s.name.lowercased()
                    return LastTermSubject(name: s.name, termID: t.id, lowerWords: low.split { !$0.isLetter }.map(String.init), lowerName: low)
                }
            } ?? []
            isTypedPattern = "^(?!(?:\(Speech.filler)|\(Speech.article)|\(Speech.lead)|\(Speech.must)|\(Speech.deed)|\(Speech.hand)|\(Speech.making)|\(one)|\(Kind.any)|i|we|you|it|he|she|they|long|short|surprise|pop|practical|written|oral|moving|final|midterm|possible|mock|another|group)\\b)(?:\\p{L}[\\p{L}'-]*\\s+){1,4}(?:\(Kind.strong))\\b"
            isPlainPattern = Pattern.words("i|we|you|he|she|it|they|that|this|there|is|are|was|were|not|no|have|has|had|can|will|bring|wear|use|\\w+'(?:m|re|s|ll|ve|d)|\(Sorter.people)|\(Speech.deed)|\(Speech.hand)|\(Speech.making)|\(one)|\(Kind.any)|\(Speech.weekday)|\(Hearing.month)|tomorrow|today|tonight")
            subjectMarkPattern = Pattern.words("(?:(?:for|in|sa) )?(?:\(several)|\(one))")
            anewPrefixPattern = "^\\s+(?:in|for|sa)\\s+(?:the |our |my )?\(one)"
        }
    }
    private let table: SubjectTable
    private var one: String { table.one }
    private var several: String { table.several }
    private static let people = "friends?|groupmates?|classmates?|family|mom|mother|dad|father|sister|brother"
    private static let near = "(?:(?:in|for|sa|from|under|with|kay|about) (?:both )?(?:our |my |the )?)?"
    private static let cutPattern = "\\s*[,;:]\\s+(?:(?:and|then|tapos|saka|tsaka|plus|but|at saka)\\b\\s*)*|\\s+(?:and|then|tapos|saka|tsaka|at saka|pati|plus|but|as well as)\\s+(?:(?:then|also)\\s+)?|\\s+(?=(?:which is|which covers|that covers|it covers|and it covers|because)\\b)|\\s+so\\s+(?=(?:i|we)(?:'ll| will| need| have| must| should)\\b)"
    private static let kindsWords = Pattern.words(Kind.any)
    private static let strongWords = Pattern.words(Kind.strong)
    private static let dateMarkPattern = Pattern.words("(?:(?:on|by|due|this|next|sa) )*(?:\(Speech.weekday)|tomorrow|today|tonight|bukas|(?:\(Hearing.month))\\.? \\d{1,2})")
    private static let earlyLeadPattern = "\\b(?:\(Speech.lead)|an?|another|our|my|the)\\s+[\\w' -]*$"
    private static let cleanStartDefault = "\(Speech.filler)|\(Speech.article)|is|are|was|were"
    private static let cleanGapPattern = "(?:\\b(?:on|in|for|at|by|of|from|with|sa|ng|this|to|during|is|are|due)\\s+)*\(gap)"
    private static let cleanStartDefaultPat = "^(?:\(cleanStartDefault)|\(Speech.lead))(?![\\p{L}\\p{N}'])\\s*"
    private static let cleanTailPat = "(?:^|\\s)(?:\(Speech.tail))$"
    private static let partPatterns: [(String, String, String)] = [
        ("RLE", "rle", Pattern.words("\(near)(?<!-)(?:rle)(?! (?:fees?|gowns?|coats?|uniforms?|partners?|kits?|materials?|equipment|aprons?|results?|tech|shoes))(?: (?:class|part|portion))?")),
        ("LEC", "lec", Pattern.words("\(near)(?<!-)(?:lec|lecture)(?! (?:fees?|gowns?|coats?|uniforms?|partners?|kits?|materials?|equipment|aprons?|results?|tech|shoes))(?: (?:class|part|portion))?")),
        ("Lab", "lab", Pattern.words("\(near)(?<!-)(?:lab|laboratory|skills lab)(?! (?:fees?|gowns?|coats?|uniforms?|partners?|kits?|materials?|equipment|aprons?|results?|tech|shoes))(?: (?:class|part|portion))?")),
    ]
    private static let kindWordsAll = Kind.all.map { ($0, Pattern.words($0.words), "^\\s+(?:\($0.words))\\b", "^\\s+(\($0.words))\\b") }
    private static let kindForPattern = "^(.*?\\p{L}.*?)\\s+(?:\(gap)\\s+)*(?:for|before|after) (?:the|our|my)\\b"
    private static let kindForCleanStart = "\(Speech.filler)|\(Speech.article)|\(Speech.hand)|\(Speech.ready)|practice|rehearse|review|study"
    private static let kindMedPattern = "\\b(?:medical|drug|blood|swab|eye|dental|urine|hearing|driving) (?:exams?|tests?|examinations?)\\b"
    private static let kindThingChore = "^\\s*(?:\(Speech.chore))\\b"
    private static let kindOtherChore = "^\\s*(?:ask|call|email|message|text|pay|buy|purchase|order|borrow|claim)\\b"
    private static let notDayPat = "(?:(?:is |was )?not|isn't|wasn't|hindi) (?:(?:due|on|the|sa) )*(?:\(Speech.weekday)|tomorrow|today|(?:\(Hearing.month))\\.? \\d{1,2}|\\d{1,2}(?:st|nd|rd|th))"
    private static let fromDayPat = "from (?:(?:due|on|the|sa) )*(?:\(Speech.weekday)|tomorrow|today|(?:\(Hearing.month))\\.? \\d{1,2}|\\d{1,2}(?:st|nd|rd|th))"
    private static let briefPat = "(?:(?:due|on|by|until|this|next|sa) )+(\(Hearing.brief.joined(separator: "|")))\\.?"
    private static let spanishWords = ["una", "dos", "tres", "k[wu]atro|cuatro", "singko|cinco", "sais|seis", "s[iy]+ete", "otso|ocho", "nu[wey]+be|nueve", "di[yes]+s|diez", "onse|once", "dose|doce"]
    private static let spanishTimePat = "(?:(?:from|between|at|by|around|before|exactly|mga|sa|until|till|starting|it'?s) )*a ?l(?:as|a) (\(spanishWords.joined(separator: "|")))( (?:y|i) (?:medya|media))?(?: (?:in the |ng |this |sa )?(morning|umaga|afternoon|hapon|evening|gabi|night|tanghali))?"
    private static let coversPat = "\\b(?:(?:and |which |that |it |it'?ll |will |also |the )*(?:covers?|covering|coverage(?: is| are| will be| includes| about)?|(?:my )?(?:topics?|part)(?: is| are| will be| includes?)|the one (?:on|about)|is about|about|regarding|tungkol sa|focus(?:es|ing)? on|(?:(?:i'?m|i am|we'?re|we are|i was|we were) )?(?:assigned|given)(?: to| the)*(?: topic)?))\\b:?\\s*"
    private static let coversBlockPat = "^[\\s\(gap)]*(?:(?:\(Speech.filler)|\(Speech.must))\\s+)*(?:email|message|text|call|ask|tell)\\b"
    private static let bringPat = "\\b(?:to )?(?:bring(?:ing)?|magdala(?: ng| kayo ng)?|dala(?:hin)?(?: ng| ang)?|wear(?:ing)?)\\b\\s*"
    private static let bringCleanStart = "\(Speech.filler)|my|our|your|an?|the"
    private static let useInOnPat = "^[\\s\(gap)]*(?:in|on) (?:a |an )?((?:\\w+ ){0,3}(?:paper|pad|folder|envelope|notebook))\\s*$"
    private static let useVerbPat = "^[\\s\(gap)]*(?:(?:\(Speech.filler)|\(Speech.must))\\s+)*(?:use|using)\\s+"
    private static let pricedPat = "\\s(?:costs?|is worth)\\s+((?:[\\w,]+ ){1,5}pesos?\\b.*)$"
    private static let fixNoPat = "(?:(?:\(Speech.no))[ ,]*)+"
    private static let announcePat = "^[\\s\(gap)]*(?:(?:\(Speech.lead)|\(Speech.must))\\s+)?(?:\(Speech.announce))"
    private static let headedStartPat = "(?:my week|this week|so)?[ ,]*(?:\(Speech.weekday)|tomorrow|(?:\(Hearing.month))\\.? \\d)"
    private static let mustStartPat = "^[\\s\(gap)]*(?:(?:\(Speech.filler))\\s+)*(?:\(Speech.must))(?![\\p{L}\\p{N}])"
    private static let handDropPat = "(?:\(Speech.hand)) (?:it|this|that|them)(?![\\s\(gap)]+to\\b)"
    private static let forWeNeedPat = "^[\\s\(gap)]*(?:(?:\(Speech.filler))\\s+)*for (?:the|our|my) [^,]*? (?=(?:we|i) (?:need|have|should|must|will|are)\\b)"
    private static let submissionOfPat = "(?<=^|[\\s\(gap)])(?:is |are )?(?:the )?(?:submission|passing) of (?:the |our |my )?"
    private static let alonePat = "^[\\s,]*(?:(?:\(Speech.filler)|on|by|this)\\s+)*(?:(?:the )?\\d{1,2}(?:st|nd|rd|th)|\(Speech.weekday)|tomorrow|(?:\(Hearing.month))\\.? \\d{1,2})[\\s,]*$"
    private static let nothingWords = Pattern.words(Speech.nothing)
    private static let moodStartPat = "^\\s*(?:(?:\(Speech.filler))[ ,]+)*(?:\(Speech.mood))\\b"
    private static let mattersDropPat = "^\\s*(?:please |can you )*(?:list|add|note|(?:my |the )?(?:to-?do )?list|(?:number|no\\.?) \\d+|\(Speech.announce))\\W*$"
    private static let takesBackPat = "^\\s*(?:(?:\(Speech.filler)|no|wait|actually|sorry)[ ,]*)*(?:(?:scratch|remove|delete|cancel|forget|erase|undo)(?: (?:that|it|this))(?: one)?|(?:scratch|remove|delete|cancel) the last one|never ?mind(?: that)?|'?wag na(?: pala)?)(?:[ .,]+|$)"
    private static let smallDescribePat = "^\\s*(?:\(Speech.filler)|\(Speech.must)|\\s)*(?:review|study|memorize|practice|be|come|arrive|use|start reviewing|just)\\b"
    private static let weightLowPat = "(?:(?:it'?s|it is|that'?s|this is|with|and|a|which is|really|so|po) )*(?:not (?:that |so |very |really |too )*(?:important|urgent|a priority)|no (?:rush|hurry)|low(?:er)?[- ]priority|minor)"
    private static let weightPriorityPats = priorities.map { ($0, "(?:(?:it'?s|it is|that'?s|this is|with|and|a|which is|really|so|po) )*\($0)[- ]priority|priority (?:is )?\($0)") }
    private static let weightVeryHighPat = "(?:(?:it'?s|it is|that'?s|this is|with|and|a|which is|really|so|po) )*(?:very|super|really|most|so) (?:important|urgent)|(?:(?:it'?s|it is|that'?s|this is|with|and|a|which is|really|so|po) )*top priority|importanteng[- ]importante"
    private static let weightHighPat = "(?:(?:it'?s|it is|that'?s|this is|with|and|a|which is|really|so|po) )*(?:important|urgent|a priority|importante)"
    private static let statusInProgressPat = "(?:it'?s |already |still |i'?m |we'?re )*(?:in progress|halfway(?: done| through)?)|(?:i|we)(?:'ve)? (?:already |just )*(?:started|begun)(?: (?:on |with )?(?:it|this|that))?(?: already)?|nasimulan ko na"
    private static let statusNotDonePat = "(?:i'?m|we'?re) (?:still )?not (?:yet )?(?:done|finished)(?: yet)?(?: with it)?|(?:that |which )?(?:i|we)(?: still)? (?:haven'?t|have not) (?:finished|completed)(?: (?:it|this|that|yet))*"
    private static let statusNotStartedPat = "(?:i|we)(?: still)? (?:haven'?t|have not|didn'?t)(?: even)? (?:start(?:ed)?|beg[ua]n|touched)(?: (?:on |with )?(?:it|this|that|yet|anything))*|(?:it'?s |still )*not (?:yet )?started(?: yet)?"
    init(today: Date, terms: [Term]) {
        self.today = today; self.terms = terms; self.table = SubjectTable.get(terms)
    }

    // What the pieces of one sentence hand on to the next
    struct Said {
        var used = false, fixing = false
        // It began a list that may go on in the next sentences: "my tasks for today are". And its deadlines are of the kind announced before.
        var lists = false, goes = false
        // A day said before the deadlines it is for, and deadlines announced before they are named: "three quizzes next week:"
        var ahead: Piece?, model: Piece?
        // The day that "the day after" counts from
        var before: Date?
        // The piece is the last one of its sentence
        var last = false
        // Its days stand before what they are for: "Monday: retdem, Tuesday: quiz". And a subject that was named for all that follows.
        // Or it ends with the subject of the next sentence.
        var headed = false, framed = false, runs = false
        // "Pathfit group 2, stress management reporting"
        var group = ""
        // Words under a subject that may turn out to be a deadline: "Micropara lab, the life cycle of ascaris, due Saturday"
        var pending: Piece?
        // Whether they may also be the words of a deadline that comes later in the sentence. If not, they wait for a day alone.
        var waits = false
        // The other subjects of "For Funda and Ethics", and pieces that led to nothing
        var others: [(Course, String)] = [], lost: [String] = []
        // The day of the quiz that will not be: "no quiz tomorrow, but a seatwork instead". And that quiz: "it's going to be on Monday".
        var instead: Date?, gone: Piece?
        // How many deadlines in a row had a day of their own. After two, the day said first is over.
        var own = 0
    }
    struct Course: Equatable { let name: String, term: Int }
    // Where words without a meaning of their own belong: they go on with what was said last
    enum Slot { case title, topic, note }
    struct Made: Equatable {
        // Set by the orders: which one it is in all that is undone, and a name she gave it herself
        var id = 0, called = ""
        var course: Course?, part = "", kind: Kind?, word = "", head = "", topic = "", notes: [String] = [], slot = Slot.title
        var due: Date?, loose = "", time = "", priority = "", status = ""
        // The sentence it was named in, and the last one that said something about it
        var turn = 0, touched = 0
        // It stands for several that were announced: "both have long tests", "two retdems for Funda"
        var stands = false
        // Its subject stood behind it: "the worksheet for Ethics"
        var after = false
        // Named with its own subject, or only inherited it; begun with a verb of its own, and what stood before it
        var named = false, verb = false, joiner = "", lent = false
        var moved = false, void = false
        var dated: Bool { due != nil || !loose.isEmpty }
        mutating func take(_ p: Piece) {
            if p.dated { due = p.due; loose = p.loose; lent = false; void = false } else if p.void { void = true }; if !p.time.isEmpty { time = p.time }; if !p.span.isEmpty { notes.append(p.span) }
            if !p.priority.isEmpty { priority = p.priority }; if !p.status.isEmpty { status = p.status }; if p.moved { moved = true }
        }
    }

    // What a deadline can be. The words for a type step back behind what it is about; a quiz, a paper or a form keeps its whole name.
    struct Kind: Equatable {
        enum Name { case own, kept, thing }
        let type: String, name: Name, words: String
        static let all = [
            Kind(type: "Retdem", name: .own, words: "retdems?|skills demos?|demos?|demonstrations?"),
            Kind(type: "Exam", name: .kept, words: "(?:(?:midterm|prelim|preliminary|final)s? )?(?:exams?|examinations?)|midterms?|prelims?|finals"),
            Kind(type: "Test", name: .kept, words: "long test|quiz|quizzes|tests?"),
            Kind(type: "RDR", name: .own, words: "rdrs?"),
            Kind(type: "Reporting", name: .own, words: "reportings?|reports?|presentations?|presenting"),
            Kind(type: "Assignment", name: .own, words: "assignments?|homeworks?|hw"),
            Kind(type: "Project", name: .own, words: "projects?"),
            Kind(type: "Activity", name: .own, words: "activity|activities"),
            Kind(type: "Assignment", name: .thing, words: "manuals?|worksheets?|papers?|essays?|reflections?|journals?|workbooks?|care plans?|ncps?|case study|case studies|case analys[ei]s|problem sets?|drug study|drug studies|concept maps?|modules?|seatworks?|exercises?|pamphlets?|brochures?|leaflets?|infographics?|scrapbooks?|portfolios?|(?:lesson|teaching) plans?|genograms?|outlines?|scripts?|drawings?|diagrams?|illustrations?"),
            Kind(type: "", name: .thing, words: "forms?|e-books?|contributions?|payments?|fees?|waivers?|permits?|requirements?|slides?|powerpoints?|ppts?|posters?|videos?|vids?|syllabus|certificates?|reviewers?|submissions?|evaluations?|evals?|speech|speeches|debates?|role ?plays?|recitations?|seminars?|webinars?|orientations?|logs?|logbooks?|checklists?|readings?"),
        ]
        static let plural = "quizzes|tests|(?:(?:midterm|prelim|preliminary|final)s? )?(?:exams|examinations)|midterms|prelims|finals|retdems|demos|reports|reportings|presentations|assignments|homeworks|projects|activities|papers|essays|rdrs|worksheets|reflections"
        static let strong = all.filter { $0.name != .thing }.map(\.words).joined(separator: "|"), any = all.map(\.words).joined(separator: "|")
    }

    // A piece of a sentence and what was understood of it. What is understood is taken out and leaves a gap.
    static let gap = "\u{2423}"
    struct Piece {
        let whole: String, joiner: String
        var text: String
        var course: Course?, part = "", kind: Kind?, word = "", due: Date?, loose = "", time = "", priority = "", status = ""
        // What it covers, what to bring for it, and what is left to be its name
        var topic = "", note = "", rest = "", span = ""
        var must = false, study = false, again = false, fix = false, moved = false, after = false
        // An order takes the day off
        var undated = false
        // She named a day there is not, such as February 30. Then no other day will do.
        var void = false
        // "Funda and Ethics quiz": the subjects after the first one
        var others: [(Course, String)] = []
        init(_ s: String, _ joiner: String) { whole = s; text = s; self.joiner = joiner }
        var plural: Bool { Pattern.find("^(?:\(Kind.plural))$", in: word) != nil }
        var dated: Bool { due != nil || !loose.isEmpty }
        var bare: Bool { clean(text).isEmpty }
        // It says when or how much, whatever else it says
        var says: Bool { dated || !time.isEmpty || !priority.isEmpty || !status.isEmpty }
        // It begins with these, behind words that mean nothing
        func starts(_ p: String) -> Bool { Pattern.find("^\\s*(?:(?:\(Speech.filler))\\s+)*(?:\(p))\\b", in: whole) != nil }
        func has(_ p: String) -> Bool { Pattern.find(Pattern.words(p), in: text) != nil }
        mutating func take(_ p: String) -> [String]? {
            guard let m = Pattern.find(Pattern.words(p), in: text) else { return nil }
            text.replaceSubrange(m.at, with: " \(gap) "); return m.parts
        }
        mutating func drop(_ p: String) -> Bool { if let m = Pattern.find("^[\\s\(gap)]*(?:\(p))(?![\\p{L}\\p{N}'])[\\s,]*", in: text) { text.removeSubrange(m.at); return true }; return false }
    }

    // What is left of a piece once the words around it are gone
    static func clean(_ s: String, start: String = Sorter.cleanStartDefault) -> String {
        var t = s.contains(gap) ? Pattern.swap(cleanGapPattern, gap, in: s).replacingOccurrences(of: gap, with: " ") : s
        t = t.split(whereSeparator: \.isWhitespace).joined(separator: " ").replacingOccurrences(of: " ,", with: ",")
        let edges = CharacterSet(charactersIn: " ,.:;-'"); var was = ""
        let startPat = start == cleanStartDefault ? cleanStartDefaultPat : "^(?:\(start)|\(Speech.lead))(?![\\p{L}\\p{N}'])\\s*"
        while was != t {
            was = t; t = t.trimmingCharacters(in: edges)
            t = Pattern.swap(startPat, "", in: t); t = Pattern.swap(cleanTailPat, "", in: t)
        }
        return t
    }

    // MARK: Taking a sentence apart

    // At commas, colons and the words between two things. Names that contain an "and" stay whole.
    func pieces(_ line: String) -> [Piece] {
        var held = table.multiWordWords.map { Pattern.all($0, in: line) } ?? []
        var cut = Pattern.all(Sorter.cutPattern, in: line).filter { c in !held.contains { $0.overlaps(c) } }
        // Subjects that share one quiz stay together. "A quiz in Funda and Ethics report" are two.
        held = Pattern.all(table.severalWords, in: line).filter { r in
            let from = cut.last { $0.upperBound <= r.lowerBound }?.upperBound ?? line.startIndex, to = cut.first { $0.lowerBound >= r.upperBound }?.lowerBound ?? line.endIndex
            return Pattern.find(Sorter.kindsWords, in: String(line[from..<r.lowerBound])) == nil || Pattern.find(Sorter.kindsWords, in: String(line[r.upperBound..<to])) == nil
        }
        cut.removeAll { c in held.contains { $0.overlaps(c) } }
        // "Bed making and wound care retdem": words before the "and" that go with the type after it, and any before those
        let starts = [line.startIndex] + cut.map(\.upperBound), ends = cut.map(\.lowerBound) + [line.endIndex]; var together: Set<Int> = []
        for i in cut.indices where Pattern.find("^[\\s,]*and\\s+$", in: String(line[cut[i]])) != nil && isTyped(String(line[starts[i + 1]..<ends[i + 1]])) {
            var j = i; while j >= 0, j == i || Pattern.find("^\\s*,\\s+$", in: String(line[cut[j]])) != nil, isPlain(String(line[starts[j]..<ends[j]])) { together.insert(j); j -= 1 }
        }
        cut = cut.enumerated().filter { !together.contains($0.offset) }.map(\.element)
        var out: [Piece] = [], from = line.startIndex, joiner = ""
        for c in cut + [line.endIndex..<line.endIndex] { out += apart(String(line[from..<c.lowerBound]), joiner); joiner = String(line[c]); from = c.upperBound }
        return out.filter { !$0.text.trimmingCharacters(in: .whitespaces).isEmpty }
    }
    // A few words of its own and then a type: "wound care retdem", not "ethics quiz" or "long test"
    private func isTyped(_ s: String) -> Bool {
        Pattern.find(table.isTypedPattern, in: s) != nil
    }
    private func isPlain(_ s: String) -> Bool {
        let t = Sorter.clean(s); return Pattern.find("^\\p{L}[\\p{L}'-]*(?: \\p{L}[\\p{L}'-]*){0,3}$", in: t) != nil && Pattern.find(table.isPlainPattern, in: t) == nil
    }
    // Two deadlines said in one breath have nothing written between them. The second begins where a subject or a type comes round again.
    private func apart(_ s: String, _ joiner: String) -> [Piece] {
        enum Mark { case subject, type, date }
        func marks(_ p: String, _ m: Mark) -> [(Mark, Range<String.Index>)] { Pattern.all(p, in: s).map { (m, $0) } }
        // "Virtue ethics" in a sentence about Ethics is what it is about
        var named: Set<String> = []; let subjects = marks(table.subjectMarkPattern, .subject).filter { m in named.insert(s[m.1].lowercased()).inserted || Pattern.find("\\p{L}\\s+$", in: String(s[..<m.1.lowerBound])) == nil || Pattern.find("(?:^|\\s)(?:\(Speech.filler)|\(Speech.article)|\(Speech.lead)|have|has|and)\\s+$", in: String(s[..<m.1.lowerBound])) != nil }
        let all = (subjects + marks(Sorter.strongWords, .type)
            + marks(Sorter.dateMarkPattern, .date)).sorted { $0.1.lowerBound < $1.1.lowerBound }
        var seen: [Mark] = [], cuts: [String.Index] = [], last: Range<String.Index>?
        for (n, (m, r)) in all.enumerated() {
            // "On Tuesday Pathfit report on Wednesday"
            if m == .subject, seen.contains(.date), !seen.contains(.subject), all[(n + 1)...].contains(where: { $0.0 == .date }) { cuts.append(r.lowerBound); seen = [m]; last = r; continue }
            let touching = last.map { !String(s[$0.upperBound..<r.lowerBound]).contains(where: \.isLetter) } ?? false
            let anew = m == .type && touching && seen == [.type, .subject] && Pattern.find(table.anewPrefixPattern, in: String(s[r.upperBound...])) != nil
            if m != .date, seen.contains(m), anew || seen.contains(.date) || seen.contains(.subject) && seen.contains(.type) && !touching { cuts.append(m == .type ? last.map { early(s, $0, r) } ?? r.lowerBound : r.lowerBound); seen = [] }
            seen.append(m); last = r
        }
        var out: [Piece] = [], from = s.startIndex
        for c in cuts + [s.endIndex] { out.append(Piece(String(s[from..<c]), from == s.startIndex ? joiner : ", ")); from = c }
        return out
    }
    // Its own words before a type come along: "a surprise quiz"
    private func early(_ s: String, _ last: Range<String.Index>, _ type: Range<String.Index>) -> String.Index {
        let between = String(s[last.upperBound..<type.lowerBound])
        let own = Pattern.find(Sorter.earlyLeadPattern, in: between) ?? Pattern.find("\\b(?:long|short|surprise|pop|practical|written|oral|moving|final|midterm|possible|\\d+-item|group \\d+(?:'s)?)\\s*$", in: between)
        return own.map { s.index(type.lowerBound, offsetBy: -between.distance(from: $0.at.lowerBound, to: between.endIndex)) } ?? type.lowerBound
    }

    // MARK: What a piece says

    private mutating func dates(_ p: inout Piece) {
        let on = Speech.on, day = Hearing.weekday
        if let m = p.take("\(on)(?:the )?same day as (?:the |our |my )?(?:\\w+ )?(\\w+)") { p.due = made.last { $0.dated && ($0.kind.map { Pattern.find("^(?:\($0.words))$", in: m[1]) != nil } ?? false) }?.due ?? said.before }
        else if p.take("\(on)(?:the )?(?:same|that) (?:day|date)(?: din| rin)?") != nil { p.due = said.before }
        else if said.before != nil, p.take("(?:before|by) (?:that|then)(?: day)?") != nil { p.due = said.before }
        else if let m = p.take("\(on)(?:the )?following (\(day))") { let from = said.before ?? made.last?.due ?? today; p.due = from.adding((weekday(m[1]) + 1 - cal.component(.weekday, from: from) + 6) % 7 + 1) }
        else if p.take("\(on)(?:the week after(?: that)?|the following week)(?! next)") != nil { p.loose = "Week of \(monday(said.before ?? today).adding(7).says("MMMM d"))" }
        else if p.take("\(on)(?:the )?weekend") != nil { p.due = monday(today).adding(6) }
        else if let m = p.take("\(on)(?:every|tuwing) (\(day))") { p.due = nearest(m[1]); p.span = "every \(p.due!.says("EEEE"))" }
        else if let m = p.take("\(on)(?:the )?(\(day)) after(?: that| next)") { let from = p.whole.lowercased().contains("after next") ? following("monday").adding(6) : said.before ?? today; p.due = from.adding((weekday(m[1]) + 1 - cal.component(.weekday, from: from) + 6) % 7 + 1) }
        else if p.take("(?:it |that |which )?(?:was |is )?(?:due|the deadline was)(?: on)? yesterday") != nil { p.due = today.adding(-1) }
        else if let m = p.take("\(on)(?:the )?week of (\(Hearing.month))\\.? (\\d{1,2})"), let d = dated(m[1], m[2]) { p.loose = "Week of \(d.says("MMMM d"))" }
        else if p.take("\(on)(?:the )?day after tomorrow|(?:sa )?makalawa") != nil { p.due = today.adding(2) }
        else if said.before != nil, p.take("\(on)(?:the )?(?:next|following) day|\(on)the day after(?: that)?|kinabukasan") != nil { p.due = said.before?.adding(1) }
        else if let d = numbered(&p) { p.due = d }
        else if let m = p.take("\(on)(?:next week(?: on)?|sa susunod na linggo(?: sa)?),? (\(day))") ?? p.take("\(on)(?:next|(?:sunod|susunod) na) (\(day))") ?? p.take("\(on)(\(day))(?: of)?(?: next week| sa susunod na linggo)") { p.due = following(m[1]) }
        else if let m = p.take("(?:a|one) week from (\(day))|(\(day)) in (?:two|2) weeks") { p.due = nearest(m[1] + m[2]).adding(7) }
        else if let m = p.take("\(on)(\(day))(?:'s)?(?: (?:morning|afternoon|evening|night))?") ?? p.take("(?:(?:due|on|by|until|this|next|sa) )+(\(Hearing.brief.joined(separator: "|")))\\.?") { p.due = m[0].lowercased().contains("this ") || p.starts("so (?:i need to |we need to |i have to )?(?:\(Speech.deed))") ? nearest(m[1]) : coming(m[1]) }
        else if p.take("\(on)(?:tomorrow|tmrw|bukas)(?:'s)?(?: (?:morning|afternoon|evening|night|ng (?:umaga|hapon|gabi)))?") != nil { week = nil; p.due = today.adding(1) }
        else if p.take("\(on)(?:later )?(?:today|tonight|ngayon(?:g araw)?|mamaya(?:ng (?:hapon|gabi))?)|this (?:morning|afternoon|evening)") != nil { p.due = today }
        else if let m = p.take("(?:in|after|within) (\(Hearing.number)|an?) (days?|weeks?)|(\(Hearing.number)|an?) (days?|weeks?) from (?:now|today)") { p.due = today.adding((Hearing.figure(m[1] + m[3]) ?? 1) * ((m[2] + m[4]).lowercased().hasPrefix("week") ? 7 : 1)) }
        else { rough(&p) }
    }
    // A date with a number in it
    private func numbered(_ p: inout Piece) -> Date? { let was = p.text, d = counted(&p); if d == nil, p.text != was { p.void = true }; return d }
    private func counted(_ p: inout Piece) -> Date? {
        let on = Speech.on, month = Hearing.month
        if let m = p.take("\(on)(?:the )?(\\d{1,2})(?:st|nd|rd|th) or (?:on )?(?:the )?(\\d{1,2})(?:st|nd|rd|th)"), let d = nth(m[1]), let other = nth(m[2]) { p.span = "or \(other.says("MMMM d"))"; return d }
        if let m = p.take("\(on)(\(month))\\.? (\\d{1,2})-(\\d{1,2})"), let d = dated(m[1], m[2]) { p.span = "\(d.says("MMMM d"))-\(m[3])"; return d }
        if let m = p.take("\(on)(\(month))\\.? (?:the )?(\\d{1,2})(?:st|nd|rd|th)?(?:,? (20\\d\\d))?(?!:|-item| items| ?[ap]m)") { return dated(m[1], m[2], m[3]) }
        if let m = p.take("\(on)(?:the )?(\\d{1,2})(?:st|nd|rd|th)? (?:of |ng )?(\(month))") { return dated(m[2], m[1]) }
        if let m = p.take("\(on)(\\d{1,2})/(\\d{1,2})(?:/(?:20)?(\\d\\d))?"), let n = Int(m[1]), (1...12).contains(n) { return dated(Hearing.months[n - 1], m[2], m[3].isEmpty ? "" : "20" + m[3]) }
        guard let m = Pattern.find("^[\\s,]*\\d{1,2}(?:st|nd|rd|th)[\\s,.]*$", in: p.text) != nil ? p.take("(\\d{1,2})(?:st|nd|rd|th)") : p.take("\(on)the (\\d{1,2})(?:st|nd|rd|th)(?! (?:topic|chapter|lesson|part|module|unit|item|quiz|week|floor|year|semester))"), let d = nth(m[1]) else { return nil }; return d
    }
    // "The 12th" is the next one there is
    private func nth(_ s: String) -> Date? {
        guard let n = Int(s), (1...31).contains(n) else { return nil }
        // Not every month has a 31st
        func on(_ month: Date) -> Date? { let d = month.adding(n - 1); return monthStart(d) == month ? d : nil }
        return n < cal.component(.day, from: today) ? on(cal.date(byAdding: .month, value: 1, to: monthStart(today))!) : on(monthStart(today))
    }
    // "Next week", "around January": near enough to plan for, not a day
    private mutating func rough(_ p: inout Piece) {
        let vague = "\(Speech.on)(?:(?:might|may|should|could) be |sometime |in |around |maybe |possibly |probably )*"
        if p.take("\(vague)(?:next week|sa susunod na linggo)") != nil { week = following("monday"); p.loose = "Week of \(following("monday").says("MMMM d"))" }
        else if p.take("\(vague)(?:this|the) week(?:end)?") != nil { week = nil; p.loose = "Week of \(following("monday").adding(-7).says("MMMM d"))" }
        else if p.take("\(vague)(?:by )?(?:the )?end of (?:the|this) month") != nil { p.loose = "End of \(today.adding(3).says("MMMM yyyy"))" }
        else if p.take("\(vague)(?:in )?next month") != nil { p.loose = "Around \(cal.date(byAdding: .month, value: 1, to: monthStart(today))!.says("MMMM yyyy"))" }
        else if let m = p.take("\(vague)(?:in |this |by )?((?:early |mid[- ]?|late |the end of |end of |the (?:first|second|third|fourth|last) week of )?)(january|february|march|april|june|july|august|september|october|november|december)(?! \\d)"), let d = dated(m[2], "28") {
            let part = m[1].replacingOccurrences(of: "the ", with: "").trimmingCharacters(in: .whitespaces); p.loose = "\(part.isEmpty ? "Around " : part.raised + (part.hasSuffix("-") ? "" : " "))\(d.says("MMMM yyyy"))"
        }
    }
    private func weekday(_ s: String) -> Int { (Hearing.week + Hearing.brief).firstIndex { Pattern.find("^(?:\($0))$", in: s) != nil }.map { $0 % 7 } ?? 0 }
    private func monday(_ d: Date) -> Date { d.adding(-((cal.component(.weekday, from: d) + 5) % 7)) }
    private func nearest(_ s: String) -> Date { let n = (weekday(s) + 1 - cal.component(.weekday, from: today) + 7) % 7; return today.adding(n == 0 ? 7 : n) }
    // The next one after today. Once she has named a day of next week, the others are in that week too: "Monday ... and on Friday".
    private mutating func coming(_ s: String) -> Date {
        if let week { return week.adding((weekday(s) + 6) % 7) }
        let d = nearest(s); if d >= following("monday") { week = following("monday") }; return d
    }
    // With "next", the one in the week that starts on Monday
    private func following(_ s: String) -> Date { today.adding(7 - (cal.component(.weekday, from: today) + 5) % 7 + (weekday(s) + 6) % 7) }
    private func dated(_ month: String, _ n: String, _ year: String = "") -> Date? {
        guard let m = Hearing.months.firstIndex(where: { month.lowercased().hasPrefix($0) }), let n = Int(n), (1...31).contains(n) else { return nil }
        // There is no February 30, and a February 29 only in some years
        func on(_ y: Int) -> Date? { let first = cal.date(from: DateComponents(year: y, month: m + 1, day: 1))!, d = first.adding(n - 1); return monthStart(d) == first ? d : nil }
        let y = Int(year) ?? cal.component(.year, from: today); return on(year.isEmpty && (m + 1, n) < (cal.component(.month, from: today), cal.component(.day, from: today)) ? y + 1 : y)
    }

    private func times(_ p: inout Piece) {
        let at = "(?:(?:from|between|at|by|around|before|exactly|mga|sa|until|till|starting|it'?s) )*", clock = "(\\d{1,2})(?::(\\d\\d))?", half = "(?:in the |ng |this |sa )?(morning|umaga|afternoon|hapon|evening|gabi|night|tanghali)"
        func say(_ h: String, _ m: String, _ half: String) -> String { "\(h):\(m.isEmpty ? "00" : m) \(half.uppercased())" }
        // Without morning or afternoon, a class starts between seven and six
        func guess(_ h: String) -> String { (7...11).contains(Int(h) ?? 0) ? "am" : "pm" }
        func part(_ s: String) -> String { ["morning", "umaga"].contains(s.lowercased()) ? "am" : "pm" }
        func short(_ h: String, _ m: String, _ half: String) -> String { h + (m.isEmpty ? "" : ":" + m) + half.lowercased() }
        let spanish = ["una", "dos", "tres", "k[wu]atro|cuatro", "singko|cinco", "sais|seis", "s[iy]+ete", "otso|ocho", "nu[wey]+be|nueve", "di[yes]+s|diez", "onse|once", "dose|doce"]
        if let m = p.take("\(at)\(clock) ?(am|pm)? ?(?:to|-|\u{2013}|until|till|and) ?\(clock) ?(am|pm)") { p.time = "\(short(m[1], m[2], m[3]))-\(short(m[4], m[5], m[6]))" }
        else if let m = p.take("\(at)\(clock) ?(am|pm)(?: \(half))?") { p.time = say(m[1], m[2], m[3]) }
        else if let m = p.take("\(at)\(clock)(?: o'?clock)? \(half)") { p.time = say(m[1], m[2], part(m[3])) }
        else if let m = p.take("\(at)a ?l(?:as|a) (\(spanish.joined(separator: "|")))( (?:y|i) (?:medya|media))?(?: \(half))?") {
            let h = "\((spanish.firstIndex { Pattern.find("^(?:\($0))$", in: m[1]) != nil } ?? 0) + 1)"; p.time = say(h, m[2].isEmpty ? "" : "30", m[3].isEmpty ? guess(h) : part(m[3]))
        }
        else if let m = p.take("(?:(?:at|by|before|around|mga|until) )+\(clock)(?: o'?clock)?(?! ?(?:-|st|nd|rd|th|/|items?|points?|pages?|weeks?|days?))") ?? p.take("(\\d{1,2}):(\\d\\d)(?: o'?clock)?"), let h = Int(m[1]), (1...12).contains(h) { p.time = say(m[1], m[2], guess(m[1])) }
        else if p.take("\(at)(?:12 )?noon|\(at)tanghali") != nil { p.time = "12:00 PM" }
        else if p.take("\(at)(?:12 )?midnight") != nil { p.time = "11:59 PM" }
    }
    private func isWord(_ n: String, in s: String) -> Bool { Hearing.words.contains(n.lowercased()) && Pattern.find("(?<!\\p{L})(?!(?:for|in|sa|from|under|with|kay|about|our|my|the|an?|is|and|\(Speech.filler))\\s)\\p{L}[\\p{L}'-]*\\s+\(n)\\b", in: s) != nil }
    // A subject can be called "Anatomy and Physiology" next to both of them, so one that is read alone is never divided again
    private func course(_ p: inout Piece, alone: Bool = false) {
        let near = Sorter.near
        if !alone, let m = Pattern.find("\(near)\(table.severalWords)", in: p.text) {
            let all = Pattern.all(table.oneWords, in: m.parts[0]).compactMap { r in var x = Piece(String(m.parts[0][r]), ""); course(&x, alone: true); return x.course.map { ($0, x.part) } }
            if all.count > 1 { p.text.replaceSubrange(m.at, with: " \(Sorter.gap) "); (p.course, p.part) = all[0]; p.others = Array(all.dropFirst()); return }
        }
        var lowText = p.text.lowercased()
        for entries in table.byTermReversed where p.course == nil {
            // The longest name first, so "Health Economics" is not taken for "econ"
            for e in entries where p.course == nil {
                if !lowText.contains(e.lower) { continue }
                if e.isWord && Pattern.find("(?<!\\p{L})(?!(?:for|in|sa|from|under|with|kay|about|our|my|the|an?|is|and|\(Speech.filler))\\s)\\p{L}[\\p{L}'-]*\\s+\(e.name)\\b", in: p.text) != nil { continue }
                // "Pay for the Funda manual" is still for the manual
                if let m = Pattern.find(e.inlinePat, in: p.text) { p.text.replaceSubrange(m.at, with: "\(Sorter.gap) \(m.parts[1])\(m.parts[2])"); p.course = Course(name: e.subject.name, term: e.termID); break }
                if let m = Pattern.find(e.takePat, in: p.text) { p.text.replaceSubrange(m.at, with: " \(Sorter.gap) "); p.course = Course(name: e.subject.name, term: e.termID); p.after = Pattern.find("^(?:for|in|sa) ", in: m.parts[0]) != nil; lowText = p.text.lowercased() }
            }
        }
        // The start of one word is enough when only one subject of this semester has it
        if p.course == nil, !table.lastTermSubjects.isEmpty {
            for w in p.text.split(whereSeparator: { !$0.isLetter }).map(String.init) where p.course == nil && w.count > 3 {
                let lw = w.lowercased()
                if ["nursing", "nurse", "health", "care", "commit", "pathology"].contains(lw) || isWord(w, in: p.text) { continue }
                let fits = table.lastTermSubjects.filter { $0.lowerWords.contains { $0.hasPrefix(lw) } }
                if fits.count == 1, p.take("\(near)\(w)") != nil { p.course = Course(name: fits[0].name, term: fits[0].termID) }
            }
        }
        if p.part.isEmpty {
            for (part, needle, pat) in Sorter.partPatterns {
                if !lowText.contains(needle) { continue }
                if let m = Pattern.find(pat, in: p.text) { p.text.replaceSubrange(m.at, with: " \(Sorter.gap) "); p.part = part; break }
            }
        }
    }
    private func weight(_ p: inout Piece) {
        if p.take(Sorter.weightLowPat) != nil { p.priority = "Low" }
        if p.priority.isEmpty {
            let low = p.text.lowercased()
            if low.contains("priority") {
                for (w, pat) in Sorter.weightPriorityPats where p.priority.isEmpty {
                    if low.contains(w.lowercased()), p.take(pat) != nil { p.priority = w }
                }
            }
        }
        if p.priority.isEmpty, p.take(Sorter.weightVeryHighPat) != nil { p.priority = "Very High" }
        if p.priority.isEmpty, p.take(Sorter.weightHighPat) != nil { p.priority = "High" }
        if p.take(Sorter.statusInProgressPat) != nil { p.status = "In Progress" }
        else if p.take("(?:it'?s |put it )*on hold") != nil { p.status = "On Hold" }
        else if p.take(Sorter.statusNotDonePat) != nil { p.status = "In Progress" }
        else if p.take(Sorter.statusNotStartedPat) != nil { p.status = "Not Started" }
    }
    // What a typed title is, by the same words, and which of them says so
    static func kind(of title: String) -> (type: String, word: String)? { var p = Piece(title, ""); findKind(&p); return p.kind.flatMap { $0.type.isEmpty ? nil : ($0.type, p.word) } }
    private func kind(_ p: inout Piece) { Sorter.findKind(&p) }
    private static func findKind(_ p: inout Piece) {
        // "Names for the debate", "a meeting for the report": what it is stands before the "for"
        var about = p.text
        if let m = Pattern.find(kindForPattern, in: about), !Sorter.clean(m.parts[1], start: kindForCleanStart).isEmpty { about = m.parts[1] }
        // A type she named beats a thing: "case study presentation" is a report
        for want in [Kind.Name.kept, .own, .thing] where p.kind == nil {
            var best: (Range<String.Index>, Kind)?
            for (k, pat, _, _) in kindWordsAll where k.name == want || want == .kept && k.name == .own { if let m = Pattern.find(pat, in: about), best == nil || m.at.lowerBound < best!.0.lowerBound { best = (m.at, k) } }
            if let (at, k) = best {
                p.kind = k; p.word = String(about[at])
                // "Exam permit", "retdem video": the last word says what it is
                if k.name != .thing {
                    let tail = String(about[at.upperBound...])
                    if let (_, _, tailCheck, tailCap) = kindWordsAll.first(where: { $0.0 != k && Pattern.find($0.2, in: tail) != nil }), let tm = Pattern.find(tailCap, in: tail) {
                        p.kind = kindWordsAll.first(where: { $0.2 == tailCheck })!.0; p.word = tm.parts[1]
                    }
                }
            }
        }
        if p.kind != nil, let m = Pattern.find(kindMedPattern, in: p.text) { p.kind = Kind(type: "", name: .thing, words: NSRegularExpression.escapedPattern(for: m.parts[0])); p.word = m.parts[0] }
        if let k = p.kind, Pattern.find(k.name == .thing ? kindThingChore : kindOtherChore, in: p.text) != nil { p.kind = Kind(type: "", name: .thing, words: k.words) }
    }
    // A note says so itself: what it covers, what to bring, where it is
    private mutating func noted(_ p: inout Piece) {
        if let m = Pattern.find(Sorter.coversPat, in: p.text), Pattern.find(Sorter.coversBlockPat, in: p.text) == nil { p.topic = String(p.text[m.at.upperBound...]); p.text = String(p.text[..<m.at.lowerBound]) }
        else if let m = Pattern.find(Sorter.bringPat, in: p.text) {
            p.note = "\(String(p.text[m.at]).lowercased().contains("wear") ? "wear" : "bring") " + Sorter.clean(String(p.text[m.at.upperBound...]), start: Sorter.bringCleanStart); p.text = String(p.text[..<m.at.lowerBound])
            // "A stethoscope and a penlight" is heard as "a stethoscope into penlight"
            p.note = Pattern.swap("^(bring \\w+) into (?!(?:the|my|our|your|an?|class|school)\\b)", "$1 and ", in: p.note)
        }
    }
    // "Use a short bond paper"
    private func used(_ p: inout Piece) {
        if let m = Pattern.find(Sorter.useInOnPat, in: p.text) { p.note = m.parts[1]; p.text = "" }
        if p.note.isEmpty, let m = Pattern.find(Sorter.useVerbPat, in: p.text) { p.note = "use " + Sorter.clean(String(p.text[m.at.upperBound...])); p.text = "" }
    }
    // "The e-book costs a thousand pesos"
    private func priced(_ p: inout Piece) { if p.note.isEmpty, let m = Pattern.find(Sorter.pricedPat, in: p.text) { p.note = Sorter.clean(m.parts[1], start: Speech.filler); p.text = String(p.text[..<m.at.lowerBound]) } }
    // False when the piece only says that the next one is a correction
    mutating func understand(_ p: inout Piece) -> Bool {
        p.fix = said.fixing; said.fixing = false
        while p.drop(Speech.filler) {}
        if p.drop(Sorter.fixNoPat) { p.fix = true; while p.drop(Speech.filler) {} }
        if let m = Pattern.find("\\s*\\b(?:pala|i mean|rather)\\s*$", in: p.text) { p.text.removeSubrange(m.at); p.fix = true }
        if p.fix, p.bare, !p.text.contains(where: \.isNumber) { said.fixing = true; return false }
        // "Not Monday" says that the next word is the right one, "moved from Monday" that this one is not
        if p.take(Sorter.notDayPat) != nil { said.fixing = true; if p.bare { return false } }
        p.moved = p.has(Speech.changed); if p.moved { _ = p.take(Sorter.fromDayPat) }
        dates(&p); if p.moved { _ = p.take("(?:(?:is|was|to) )*\(Speech.changed)(?: to)?") }
        if let m = Pattern.find(Sorter.announcePat, in: p.text) { if m.parts[0].contains(Sorter.gap) { said.ahead = p; said.lists = p.dated }; p.text.removeSubrange(m.at) }
        if p.dated, said.ahead == nil, made.last?.turn != turn, p.starts(Sorter.headedStartPat) { said.headed = true }
        p.again = p.has("also|too|as well|din|rin") || Pattern.find("\\b(?:also|and|too)\\b", in: p.whole + " " + p.joiner) != nil
        if p.dated, said.ahead == nil, p.joiner.isEmpty, !(isClose && p.starts("it|they")), Pattern.find("^\\s*(?:(?:so|and|then|for|by|on)\\s+)*\(Sorter.gap)", in: p.text) != nil { said.ahead = p }
        times(&p); weight(&p)
        // "For the Pcom report we need to make a script", "the submission of the reflection paper"
        if let m = Pattern.find(Sorter.forWeNeedPat, in: p.text) { var end = Piece(m.parts[0], ""); course(&end); p.course = end.course; p.part = end.part; p.text.removeSubrange(m.at)
            // "For the retdem on Friday we need to remove nail polish": with a day it is the retdem that is due, and the rest is its note
            if p.dated, m.parts[0].contains(Sorter.gap), Pattern.find(Sorter.kindsWords, in: p.text) == nil { kind(&end); if let k = end.kind, k.name != .thing { while p.drop(Speech.must) {}; p.kind = k; p.word = end.word; p.note = Sorter.clean(p.text); p.text = "" } }
        }
        if let m = Pattern.find(Sorter.submissionOfPat, in: p.text) { p.text.removeSubrange(m.at) }
        noted(&p); priced(&p); used(&p); p.must = Pattern.find(Sorter.mustStartPat, in: p.text) != nil
        while p.drop(Speech.filler) || p.drop(Speech.must) {}
        _ = p.drop(Sorter.handDropPat); p.study = p.drop(Speech.ready); if p.course == nil { course(&p) }
        // Behind a note only a subject after "for" is meant, not a word of the note itself
        if p.course == nil, p.topic.isEmpty, let m = Pattern.find("\\b(?:for|in|sa) [\\w ]+$", in: p.note) {
            var end = Piece(m.parts[0], ""); course(&end); if end.course != nil, end.bare { p.course = end.course; p.part = end.part; p.note = Sorter.clean(String(p.note[..<m.at.lowerBound])) }
        }
        if p.course == nil, let m = Pattern.find("\\b(?:for|in|sa) [\\w ]+$", in: p.topic) {
            var end = Piece(m.parts[0], ""); course(&end); if end.course != nil, end.bare { p.course = end.course; p.part = end.part; p.topic = String(p.topic[..<m.at.lowerBound]) }
        }
        while p.drop(Speech.filler) || p.drop(Speech.must) || p.drop(Speech.article) {}
        kind(&p); p.rest = Sorter.clean(p.text); if Pattern.find("^(?:starts?|begins?|ends?|resumes?)$", in: p.rest) != nil { p.rest = p.course == nil && p.part.isEmpty ? "" : "\(p.part.isEmpty ? "class" : p.part) \(p.rest)" }; p.topic = Sorter.clean(p.topic); if !p.topic.isEmpty { p.note = "" }
        return true
    }

    // MARK: Around an order

    // What comes after an order starts afresh, so it is neither a correction nor more about the sentence before it
    mutating func pause() { turn += 1; said = Said(before: made.last?.due); titled = false; announced = nil }
    mutating func erase(_ i: Int) { made.remove(at: i); if let a = announced { announced = a.at == i ? nil : (a.model, a.at > i ? a.at - 1 : a.at) }; said.before = made.last?.due }
    mutating func insert(_ m: Made, at i: Int) { made.insert(m, at: i); if let a = announced, a.at >= i { announced = (a.model, a.at + 1) } }

    // MARK: Sorting

    mutating func read(_ line: String) {
        turn += 1; said = Said(fixing: said.fixing, before: made.last?.due); said.framed = titled; titled = false; first = made.count; let all = pieces(line); var none: [String] = []
        // "On the 11th, funda retdem, on the 12th, micropara quiz": every day stands before what it is for
        let alone = all.map { Pattern.find(Sorter.alonePat, in: $0.whole) != nil }
        if alone.first == true, alone.last == false, alone.filter({ $0 }).count > 1 { said.headed = true }
        if all.count == 2, alone.last == true, Pattern.find("^\\s*(?:yeah|yes|yep|yup)\\s*$", in: all[0].whole) != nil, isClose { said.fixing = true }
        for (n, said1) in all.enumerated() where !(n == 0 && said.fixing && all.count == 2 && all[0].bare) {
            said.last = n == all.count - 1
            guard let piece = takesBack(said1) else { said.used = true; continue }
            if Pattern.find(Sorter.nothingWords, in: piece.whole) != nil || Pattern.find(Sorter.moodStartPat, in: piece.whole) != nil && Pattern.find(Sorter.strongWords, in: piece.whole) == nil {
                none.append(piece.whole.raised); var p = piece; if understand(&p) { said.gone = p; said.instead = p.due }; said.ahead = nil; if let c = p.course { about = c; part = p.part; said.framed = true }; continue
            }
            var p = piece; guard understand(&p) else { said.used = true; continue }
            if carriesOn(p) || groups(p) || forAll(p) || corrects(p) || again(p) || namesAgain(p) || describes(p) || refers(p) || frames(p) || belongs(p) { said.used = true }
            else if begins(p) { said.used = true; begin(p) }
            else {
                if let c = p.course { about = c; part = p.part; said.framed = true }
                wait(p)
            }
        }
        // "Org shirt, 350 pesos, Friday"
        if first == made.count, let w = said.pending, !said.waits, let a = said.ahead, a.dated, said.model == nil { said.pending = nil; add(a, head: verbed(w), topic: w.topic, note: w.note) }
        titled = said.runs || first == made.count && said.framed && made.last?.touched != turn
        if first == made.count, let a = said.ahead, a.dated, a.course == nil, a.bare, all.count == 1 || made.last.map({ !$0.loose.isEmpty }) ?? false {
            if heading == nil, let i = made.indices.last, turn - made[i].touched == 1, made[i].due == nil { let its = made[i].turn; for k in made.indices where made[k].turn == its && !made[k].dated || k == i { made[k].take(a); touch(k) } } else { heading = a }
        }
        // Several were announced and none was named: then the announcement is the deadline
        if let m = said.model, !made.contains(where: { $0.turn == turn }) { add(m, head: Sorter.clean(m.text)); announced = made.last!.named ? nil : (m, made.count - 1); if let d = m.due { week = monday(d) } } else {
            // "Quiz, quiz, quiz. Funda on Monday": types alone announce as well
            let bare = (min(first, made.count)..<made.count); announced = said.goes ? said.model.map { ($0, made.count) } : nil
            if !bare.isEmpty, all.count == bare.count, bare.allSatisfy({ made[$0].course == nil && !made[$0].dated && made[$0].kind != nil && made[$0].kind == made[first].kind && made[$0].head.lowercased() == made[$0].word.lowercased() && made[$0].notes.isEmpty }), var p = all.last, understand(&p) { announced = (p, first) }
        }
        share(from: min(first, made.count)); if said.lists, first < made.count, let a = said.ahead { heading = a }
        if said.used { left += none + (said.lost + [said.pending?.whole ?? ""]).filter(Sorter.matters).map(\.raised) } else if Sorter.clean(line).split(separator: " ").count > 2 { left.append(line.raised) }
    }
    // Words that may turn out to be a deadline once a day is named
    private mutating func wait(_ p: Piece) {
        let named = said.framed || !said.group.isEmpty || p.starts("the|my|our"), empty = p.rest.isEmpty && p.note.isEmpty && p.topic.isEmpty
        // "Next week is crazy" says something about the week, "the same time" about the one before
        if empty || isHere || p.dated && !named || Pattern.find("^(?:week|day|schedule|list|month|you|(?:the )?same .*|(?:number|no\\.?) \\d+|\(Sorter.people))$", in: p.rest) != nil {
            said.lost.append(p.whole)
        }
        else if var w = said.pending {
            if Pattern.find("^(?:\(Speech.looks))$", in: p.rest) != nil { w.note += (w.note.isEmpty ? "" : "; ") + p.rest } else if !p.rest.isEmpty { w.rest += (p.joiner.contains("and") ? " and " : ", ") + p.rest } else { w.note += (w.note.isEmpty ? "" : "; ") + p.note + p.topic }
            said.pending = w
        } else { said.pending = p; said.waits = named && !p.rest.isEmpty }
    }
    // Talk is not worth a line under the list, what could be a deadline is
    private static func matters(_ s: String) -> Bool {
        clean(s).split(separator: " ").count > 1 && Pattern.find(Sorter.mattersDropPat, in: s) == nil && (s.contains(where: \.isNumber) || Pattern.find(Sorter.kindsWords, in: s) != nil || !Piece(s, "").starts("(?:i|we|you|it|he|she|they|that|this|there)(?:'\\w+)?|same|number|no"))
    }
    private var isHere: Bool { made.last?.touched == turn }
    private var isClose: Bool { made.last.map { turn - $0.touched <= 1 } ?? false }
    private var inNote: Bool { isHere && made.last?.slot == .note }
    // Without a type of its own it may still belong to the deadline before it
    private func isLoose(_ p: Piece) -> Bool { p.kind == nil || inNote && p.kind!.name == .thing && !p.must && p.course == nil && !p.dated && Pattern.find("\\b(?:then|also|tapos)\\b", in: p.joiner + p.whole) == nil }
    private mutating func touch(_ i: Int) { made[i].touched = turn; said.before = made[i].due ?? said.before }
    private mutating func note(_ i: Int, _ s: String) { made[i].notes.append(s); made[i].slot = .note }

    // "Scratch that" takes back the last one. What is said right after it goes on as usual.
    private mutating func takesBack(_ p: Piece) -> Piece? {
        guard let m = Pattern.find(Sorter.takesBackPat, in: p.whole) else { return p }
        if !made.isEmpty { made.removeLast() }; said.before = made.last?.due
        let rest = String(p.whole[m.at.upperBound...]); return rest.isEmpty ? nil : Piece(rest, "")
    }
    // "Both high priority"
    private mutating func forAll(_ p: Piece) -> Bool {
        guard p.kind == nil, !made.isEmpty, Pattern.find("^(?:both|all|each|everything|they|those|lahat)(?: of (?:them|those|these))?(?: are| is)?$", in: Sorter.clean(p.text, start: Speech.filler)) != nil else { return false }
        let from = made.contains { $0.turn == turn } ? turn : turn - 1
        for i in made.indices where made[i].turn >= from { made[i].take(p); if let c = p.course, made[i].course == nil || !made[i].named { made[i].course = c; made[i].named = true; about = c } }
        return true
    }
    // "No wait, Thursday"
    private mutating func corrects(_ p: Piece) -> Bool {
        guard p.fix, let i = made.indices.last, p.note.isEmpty, p.topic.isEmpty, p.kind == nil ? p.rest.isEmpty : p.rest.split(separator: " ").count <= 3, p.says || p.course != nil || p.kind != nil || !p.part.isEmpty else { return false }
        // "On the 12th or 13th. Yeah, 13th."
        if p.due != nil { made[i].notes.removeAll { $0.hasPrefix("or ") } }; made[i].take(p)
        if let c = p.course { made[i].course = c; made[i].named = true; made[i].part = p.part; about = c; part = p.part } else if !p.part.isEmpty { made[i].part = p.part; part = p.part }
        if let k = p.kind { made[i].kind = k; made[i].word = p.word; made[i].head = p.rest }
        touch(i); return true
    }
    // "Pathfit group 2, stress management reporting": the group goes in front of what comes next
    private mutating func groups(_ p: Piece) -> Bool {
        if isClose, let i = made.indices.last, let m = Pattern.find("\\b(?:i'?m|we'?re|i am|we are)(?: in| part of| assigned to)? (group \\d+)$", in: p.whole), Pattern.find("\\bgroup \\d", in: made[i].head) == nil { made[i].head = "\(m.parts[1]) \(Pattern.swap("^group ", "", in: made[i].head.isEmpty ? made[i].word : made[i].head))"; touch(i); return true }
        guard p.kind == nil, !isHere, !p.starts("we"), Pattern.find("^group \\d+$", in: p.rest) != nil else { return false }
        said.group = p.rest; if let c = p.course { about = c; part = p.part; said.framed = true }; return true
    }
    // "And we will present it on the 27th": the same thing once more, as a report
    private mutating func again(_ p: Piece) -> Bool {
        guard isClose, p.dated, let l = made.last else { return false }
        // "A mock retdem on Friday, and the actual one is on the 19th"
        if p.kind == nil, l.kind != nil, let m = Pattern.find("^(actual|real|second|other|final|next|last)(?: one)?$", in: p.rest) { var twin = l; twin.head = "\(m.parts[1]) \(l.word)"; twin.turn = turn; twin.touched = turn; twin.due = nil; twin.loose = ""; twin.time = ""; twin.topic = ""; twin.notes = []; twin.take(p); made.append(twin); said.before = p.due ?? said.before; return true }
        guard Pattern.find("\\b(?:present(?:ing)?|report(?:ing)?|defend(?:ing)?) (?:it|this|that|them)\\b", in: p.whole) != nil else { return false }
        var m = Made(); m.course = l.course; m.part = l.part; m.named = l.named; m.kind = Kind.all.first { $0.type == "Reporting" }; m.word = "presentation"; m.turn = turn; m.touched = turn
        m.head = "\(l.head.isEmpty ? l.word : l.head) presentation"; m.topic = l.topic; m.verb = true; m.take(p); made.append(m); said.before = p.due ?? said.before; return true
    }
    // "I need to print it by Friday", "I need to pay by January 8": what to do with the last one
    private mutating func refers(_ p: Piece) -> Bool {
        // "I'm done with the worksheet, I just need to print it"
        if let g = said.gone, !isHere, p.course == nil, p.kind == nil, let m = Pattern.find("^(\(Speech.chore)) (?:it|them|this|that)$", in: p.rest) { said.gone = nil; add(p, head: "\(m.parts[1]) the \(Pattern.swap("^(?:(?:i'?m|i am|we'?re|we are|i|we) )?(?:already |just )*(?:done|finished|submitted|passed)(?: with)? ", "", in: verbed(g)))"); if let c = g.course { made[made.count - 1].course = c }; return true }
        guard isClose, let i = made.indices.last, p.course == nil, p.kind == nil else { return false }
        // "And upload it to the drive", "and submit it to ma'am Santos"
        if let m = Pattern.find("^(\(Speech.deed)|\(Speech.hand)) (?:it|them|this|that) ((?:to|on|in|at|with|via|through|sa) .+)$", in: p.rest) { note(i, "\(m.parts[1].lowercased()) \(m.parts[2])"); if made[i].due == nil { made[i].take(p) }; touch(i); return true }
        guard let m = Pattern.find("^(\(Speech.chore))(?: (?:for )?(?:it|them|this|that))?$", in: p.rest), made[i].kind?.name ?? .thing == .thing, !made[i].verb, p.must || Pattern.find(" ", in: p.rest) != nil else { return false }
        made[i].head = "\(m.parts[1].raised) \(m.parts[1].lowercased() == "pay" && Pattern.find("\\b(?:fees?|dues|balance|tuition|bills?|contributions?)\\b", in: made[i].head) == nil ? "for " : "")the \(made[i].head)"; made[i].verb = true; made[i].take(p); touch(i); return true
    }
    // "The quiz is on Monday" is about a quiz already named
    private mutating func namesAgain(_ p: Piece) -> Bool {
        // "The Pcom quiz got moved to Friday": the one said before has another day now
        if p.moved, p.dated, let k = p.kind {
            let same = made.indices.filter { made[$0].dated && made[$0].kind == k && (p.course == nil || made[$0].course == p.course) && (p.part.isEmpty || made[$0].part.isEmpty || made[$0].part == p.part) }
            if let i = same.last, p.course != nil || same.count == 1 || turn - made[i].touched <= 1 { made[i].take(p); touch(i); return true }
        }
        guard let k = p.kind, k.name != .thing || p.dated, p.starts("the|that|this|it'?s an?|it is an?|yung"), p.says || !p.topic.isEmpty || !p.note.isEmpty || Pattern.find("it'?s|it is", in: p.whole) != nil,
              let i = made.indices.last(where: { made[$0].kind?.type == k.type && (p.course == nil || made[$0].course == p.course) && (!made[$0].dated || !p.dated) && turn - made[$0].turn <= 6 }) else { return false }
        made[i].take(p); if !p.topic.isEmpty { made[i].topic = p.topic; made[i].slot = .topic }; if !p.note.isEmpty { note(i, p.note) }
        if p.rest.count > made[i].head.count { made[i].head = p.rest; made[i].word = p.word }
        touch(i); return true
    }
    // "The interview form. Pages 11 to 15.", "the lab manual. Experiment 2, due in two weeks": a pause in the middle of it
    private mutating func carriesOn(_ p: Piece) -> Bool {
        guard p.joiner.isEmpty, isClose, !isHere, let i = made.indices.last, p.course == nil, !p.must, made[i].kind?.name == .thing, made[i].topic.isEmpty, !p.dated || !made[i].dated, let m = Pattern.find("^(pages?|p\\.|experiments?|exercises?|chapters?|parts?|units?|cases?) \\d[\\d&, -]*$", in: p.rest) else { return false }
        made[i].head += (m.parts[1].lowercased().hasPrefix("p") && !m.parts[1].lowercased().hasPrefix("part") ? " " : ", ") + p.rest; made[i].take(p); touch(i); return true
    }
    // "It's a video about hand hygiene", "it should be handwritten", "we're the affirmative side": more about the last one
    private mutating func describes(_ p: Piece) -> Bool {
        guard isClose, let i = made.indices.last, !p.dated, p.course == nil else { return false }
        // "Meeting with my groupmates tomorrow. For the Pathfit report."
        if !isHere, p.joiner.isEmpty, p.kind != nil, p.starts("for (?:the|our|my)"), p.rest.lowercased() == p.word.lowercased(), !made[i].head.isEmpty { made[i].head += " for the \(p.word)"; touch(i); return true }
        // "There's something due on the 19th, I think it's a position paper"
        if made[i].head.lowercased() == "something", let k = p.kind { made[i].kind = k; made[i].word = p.word; made[i].head = verbed(p); made[i].take(p); touch(i); return true }
        // "An assignment, make a lesson plan"
        if isHere, made[i].kind?.type == "Assignment", made[i].kind?.name == .own, made[i].topic.isEmpty, Sorter.clean(made[i].head).lowercased() == made[i].word.lowercased(), p.kind?.name == .thing, !p.joiner.contains("and"), !p.again { made[i].topic = verbed(p); made[i].slot = .topic; made[i].take(p); touch(i); return true }
        // "The econ test on Thursday, possible"
        if isHere, p.kind == nil, let m = Pattern.find("^(?:just |only |still )*(possible|tentative)$", in: p.rest) { maybe(i, m.parts[1]); return true }
        // "Homework, exercise 3": which one it is
        if let k = made[i].kind, made[i].topic.isEmpty, p.kind == nil || p.kind!.name == .thing || p.kind == k, Pattern.find("^(?:\(Speech.chapter)|worksheets?|activity|case|number) \\d", in: p.rest) != nil, k.name != .thing || p.kind != nil {
            if k.name == .thing { made[i].head += " (\(p.rest))" } else { made[i].topic = p.rest; made[i].slot = .topic }; made[i].take(p); touch(i); return true
        }
        if isHere, p.kind == nil || p.kind!.name == .thing, let m = Pattern.find("^\\s*(?:(?:\(Speech.filler))\\s+)*(?:we|you|i)(?:'ll| will)?(?: also| still)* (need) (?!to\\b)", in: p.whole) { note(i, "need " + Sorter.clean(String(p.whole[m.at.upperBound...]))); touch(i); return true }
        if isHere, p.kind == nil, !p.must, let m = Pattern.find("^\\s*(?:(?:\(Speech.filler))\\s+)*(?:(?:we|you|they)(?:'re|'ll|'ve| are| will)?\\b|(?:i'?m|i am) (?=in charge))", in: p.whole) { note(i, Pattern.swap("^be ", "", in: Sorter.clean(String(p.whole[m.at.upperBound...])))); touch(i); return true }
        guard let m = Pattern.find("^\\s*(?:(?:\(Speech.filler))\\s+)*(?:(?:it|they|this|that)(?:'s|'re|'ll| is| are| will| should| must| has to| have to| needs? to)|it|they)(?: be)?(?: done| submitted| passed| made)?\\b", in: p.whole) else { return false }
        let more = Sorter.clean(String(p.whole[m.at.upperBound...]))
        if let k = made[i].kind, k.name != .thing, p.kind?.name == .thing, made[i].topic.isEmpty { made[i].topic = p.topic.isEmpty ? p.rest : "\(p.rest) about \(p.topic)"; made[i].slot = .topic; touch(i); return true }
        if Pattern.find("^(?:\(Speech.looks))\\b", in: more) != nil { made[i].notes.append(more); touch(i); return true }
        // "But that's just possible"
        if let m = Pattern.find("^(?:just |only |still )*(possible|tentative)$", in: more), !made[i].head.isEmpty || !made[i].word.isEmpty { maybe(i, m.parts[1]); return true }
        // "It takes two hours"
        if p.kind == nil, p.topic.isEmpty, p.note.isEmpty, !p.says, !more.isEmpty {
            if let k = made[i].kind, k.name != .thing, made[i].topic.isEmpty, Pattern.find("(?:'s|'re|is|are)$", in: m.parts[0]) != nil { made[i].topic = more; made[i].slot = .topic } else { note(i, more) }
            touch(i); return true
        }
        return false
    }
    private mutating func maybe(_ i: Int, _ s: String) { made[i].head = "\(s) \(made[i].head.isEmpty ? made[i].word : made[i].head)"; touch(i) }
    // Only a subject, a day, a time or a weight. Said first, it is for everything after it.
    private mutating func frames(_ p: Piece) -> Bool {
        let small = Pattern.find("^(?:required|needed|mandatory|optional|graded)$", in: p.rest) != nil
        guard isLoose(p), p.kind == nil, p.rest.isEmpty || small && isClose, p.topic.isEmpty, p.note.isEmpty, !(p.study && p.dated && p.course != nil) else { return false }; if small { note(made.count - 1, p.rest) }
        let names = p.course != nil || !p.part.isEmpty; guard names || p.says else { return true }
        // "The quiz tomorrow is cancelled, it's going to be on Monday"
        if p.dated, !names, !isHere, let g = said.gone, g.kind != nil, p.starts("it|they|that") { said.gone = nil; var moved = p; moved.course = g.course; moved.part = g.part; moved.moved = true; add(moved, like: g, head: Pattern.swap("\\s*(?:is|are|was|were|has been|got)?\\s*(?:\(Speech.nothing)).*$", "", in: verbed(g))); return true }
        // "I have a quiz tomorrow. It's in micropara."
        if let c = p.course, !p.dated, isClose, p.starts("it|that|this|for|in|sa"), let i = made.indices.last, made[i].course == nil { made[i].course = c; made[i].part = p.part; made[i].named = true; made[i].after = true; about = c; part = p.part; made[i].take(p); touch(i); return true }
        if names, p.dated || announced?.model.dated == true && !isHere, said.model == nil, let a = announced, a.at <= made.count { made.removeSubrange(a.at...); first = made.count; said.model = a.model; said.goes = true; announced = nil }
        if names, let m = said.model { if !fills(p, like: m) { add(p, like: m, head: "") }; return true }
        // "And another one in health economics", "on Monday, Tuesday and Thursday"
        let turns = said.headed && p.dated && !names
        if let i = made.indices.last, names || p.dated, !turns, isClose && p.has("another|one more|isa pa") || isHere && p.dated && made[i].due != nil && !made[i].lent && !p.joiner.isEmpty && p.due != made[i].due {
            var twin = made[i]; twin.turn = turn; twin.touched = turn; twin.due = nil; twin.loose = ""
            // "And for Funda, it's on the 21st"
            if let c = p.course ?? (said.framed && about != made[i].course ? about : nil) { twin.course = c; twin.part = p.part; twin.named = true; twin.time = ""; twin.topic = ""; twin.notes = []; about = c; part = p.part }
            twin.take(p); made.append(twin); said.before = p.due ?? said.before; return true
        }
        if names {
            // Starting a new subject or part section ends any sticky date heading from the previous section
            if heading != nil, !isHere, !p.dated, (!p.part.isEmpty && !part.isEmpty && p.part != part) || (p.course != nil && about != nil && p.course != about) { heading = nil }
            if isHere, let i = made.indices.last, !made[i].named, p.starts("for|in|sa|that'?s|it'?s") || p.joiner.isEmpty || made[i].course == nil || said.last && !p.dated && made.count - first == 1 {
                for i in made.indices where made[i].turn == turn && !made[i].named { made[i].course = p.course ?? made[i].course; if !p.part.isEmpty { made[i].part = p.part }; made[i].named = true }
            }
            if let c = p.course { about = c; said.others = p.others }; said.framed = about != nil; part = p.part
            if !p.dated, p.time.isEmpty { return true }
        }
        guard p.says else { return true }
        if p.dated || !p.time.isEmpty && said.ahead?.dated == true, !isHere, said.waits || names, let w = said.pending { said.pending = nil; add(p, head: verbed(w), topic: w.topic, note: w.note); return true }
        // "Pages 11 to 15. Also on Monday, there's a quiz": then what came before it is due on Monday too
        if let i = made.indices.last, isClose, !isHere, p.again, p.dated, !made[i].dated { made[i].take(p); touch(i) }
        else if let i = made.indices.last, !turns, isHere || isClose && said.ahead == nil && (p.starts("it|that|this|due|deadline|on|by|at|also|in progress|i|high|low|very|not") && !made[i].dated || !p.status.isEmpty || !p.priority.isEmpty && !p.dated) { made[i].take(p); said.before = made[i].due ?? said.before; return true }
        var a = turns ? p : said.ahead ?? p; a.text = p.text; if p.dated { a.due = p.due; a.loose = p.loose }; if !p.time.isEmpty { a.time = p.time }; said.ahead = a; return true
    }
    // "Two retdems for Funda, one is bed making on January 11": the first of them has been named already
    private mutating func fills(_ p: Piece, like m: Piece, topic: String = "") -> Bool {
        guard p.dated, let i = made.firstIndex(where: { $0.stands && turn - $0.turn <= 1 && $0.kind == m.kind && (p.course == nil || $0.course == p.course) }) else { return false }
        made[i].stands = false; made[i].take(p); if !topic.isEmpty { made[i].topic = topic; made[i].slot = .topic }; touch(i); return true
    }
    // Words that say more about a deadline without naming another
    private mutating func belongs(_ p: Piece) -> Bool {
        // "We present on January 20"
        if isHere, let i = made.indices.last, p.dated, !made[i].dated, p.course == nil, Pattern.find("^(?:(?:we|i|they)(?:'ll| will| are going to)? (?:present|report|submit|pass|defend|perform|take|have|do)(?: it| that| this)?|(?:present|submit|pass|defend|perform)(?: it| that| this)?)$", in: p.rest) != nil { made[i].take(p); touch(i); return true }
        guard isLoose(p) else { return false }
        // "Retdem, retdem. Bed bath on the 12th and wound care on the 14th."
        if p.course == nil, p.dated, !p.must, !p.rest.isEmpty, let a = announced, a.at <= made.count { made.removeSubrange(a.at...); first = made.count; said.model = a.model; said.goes = true; announced = nil }
        if let m = said.model, m.kind?.name == .own, p.course == nil, p.dated, !p.must, !p.rest.isEmpty { let what = Pattern.swap("^(?:(?:the )?(?:first|second|third|last|next|other)|one|another)(?: one)?(?: (?:is|on|about))*\\s+", "", in: p.rest); if !fills(p, like: m, topic: what) { add(p, like: m, head: "", topic: what) }; return true }
        // "Three quizzes next week: Funda on Monday, Pcom on Tuesday"
        if let m = said.model, p.course != nil, !p.must { add(p, like: m, head: "", topic: p.topic, note: p.note); said.before = p.due ?? said.before; return true }
        if !isHere, let w = said.pending, !w.note.isEmpty, w.rest.isEmpty, p.course == nil, p.kind == nil, !p.must, p.note.isEmpty, !p.rest.isEmpty, !p.joiner.isEmpty, !p.starts(Speech.deed) {
            let whole = w.note + (p.joiner.contains("and") ? " and " : ", ") + p.rest; if !p.dated { said.pending!.note = whole } else { said.pending = nil; add(p, head: "", note: whole) }; return true
        }
        guard let i = made.indices.last else { return false }
        // What to bring, wear or read again belongs to the deadline before it, unless it has a subject or a day of its own
        let small = !p.note.isEmpty || !p.topic.isEmpty || Pattern.find(Sorter.smallDescribePat, in: p.whole) != nil
        // "The coverage is vital signs for Health Assessment RLE. We have a retdem": the end of it is the heading of the next sentence
        if !p.topic.isEmpty, isClose, let c = p.course, !p.dated, p.rest.isEmpty, made[i].named, made[i].topic.isEmpty, c != made[i].course, !made.contains(where: { $0.course == c }) {
            made[i].topic = p.topic; made[i].slot = .topic; about = c; part = p.part; said.runs = true; touch(i); return true
        }
        if small, isClose, isHere || said.ahead?.dated != true, p.course == nil && (!p.dated || isHere && (!made[i].dated || p.due == made[i].due)) {
            if p.topic.isEmpty { note(i, p.note.isEmpty ? p.rest : p.note) } else if made[i].topic.isEmpty { made[i].topic = p.topic; made[i].slot = .topic } else { note(i, p.topic) }
            made[i].take(p); touch(i); return true
        }
        let go = p.joiner.contains("and") ? " and " : p.joiner.contains(":") ? ": " : Pattern.find("^(?:from|with|for)\\b", in: p.rest) != nil ? " " : ", "
        // "It covers history and vital signs Funda lecture": the end of it is a heading for what comes next
        if isHere, let c = p.course, made[i].named, made[i].slot != .title, !p.must, !p.dated, !p.rest.isEmpty, p.text.trimmingCharacters(in: .whitespaces).hasSuffix(Sorter.gap), Pattern.find("\\b(?:for|in|of|about|from|sa)(?: \\w+){1,4}$", in: p.whole) == nil {
            if made[i].slot == .topic { made[i].topic += go + p.rest } else { made[i].notes[made[i].notes.count - 1] += go + p.rest }
            about = c; part = p.part; said.runs = true; touch(i); return true
        }
        // Words that go on with the last ones: "gloves", "and tissue"
        guard isHere, !p.must, !p.starts("(?:i|he|she)(?:'(?:m|ll|ve|d|s))?"), p.course == nil || !made[i].named && !made[i].dated && !p.joiner.isEmpty && !p.rest.isEmpty, p.topic.isEmpty, p.note.isEmpty, !p.starts("(?:to )?(?:\(Speech.deed))\\s+\\S+"), made[i].slot == .note || !p.dated || p.rest.isEmpty || made[i].due == nil || made[i].lent || p.due == made[i].due else { return false }
        if let c = p.course { made[i].course = c; made[i].part = p.part; made[i].named = true; about = c; part = p.part } else if made[i].part.isEmpty { made[i].part = p.part }
        if let m = Pattern.find("^\\s*(?:at|in|sa) (?:the |our )?(?=library|lobby|gym|clinic|hospital|campus|school|classroom|auditorium|court|field|office|cafeteria|canteen|mall|church|avr|chapel)", in: p.whole) { made[i].notes.append(Sorter.clean(String(p.whole[m.at.upperBound...]))); made[i].slot = .title }
        else if Pattern.find("^(?:room|rm|jcr)?\\.? ?[a-z]{0,3}-?\\d{2,4}$|^(?:\(Speech.looks))$", in: p.rest) != nil { made[i].notes.append(Pattern.swap("^(?:on|in) (?:the )?(?=moodle|drive)", "", in: p.rest)); made[i].slot = .title }
        else if made[i].slot == .note, !made[i].notes.isEmpty { made[i].notes[made[i].notes.count - 1] += go + p.rest }
        else if made[i].slot == .topic { made[i].topic += go + p.rest }
        else if made[i].kind?.name == .thing || made[i].kind == nil { made[i].head += (Pattern.find("^pages?\\b", in: p.rest) != nil ? " " : go) + p.rest }
        else { made[i].topic = p.rest; made[i].slot = .topic }
        made[i].take(p); said.before = made[i].due ?? said.before; return true
    }
    // A type makes a deadline, and so does something to do, or a subject with a day and words
    private func begins(_ p: Piece) -> Bool {
        !isLoose(p) || p.must || p.study && p.dated && p.course != nil || Pattern.find("^\\s*(?:\(Speech.deed)|\(Speech.hand)|\(Speech.making))\\b", in: p.rest) != nil && !isHere || Pattern.find("^\\s*(?:\(Speech.deed)) ", in: p.rest) != nil || !p.note.isEmpty && (p.course != nil || p.dated || said.ahead?.dated == true)
            // One more in a row of them: "the funda assignment, the micropara worksheet and the ethics reading"
            || p.course != nil && isHere && !p.rest.isEmpty && !p.joiner.isEmpty
            || (p.course != nil || said.framed) && (p.dated || said.ahead?.dated == true || !p.time.isEmpty || !p.status.isEmpty || !p.priority.isEmpty) && !p.rest.isEmpty
            // A day to come and words of its own, unless it only goes on about something: "it's on Friday"
            || p.due.map { $0 > today } ?? false && !p.rest.isEmpty && !p.starts("it|they|he|she|you|that'?s|that is|this is|i'?m|i am|i(?: \\w+)? (?:think|guess|hope|feel)")
    }
    private mutating func begin(_ q: Piece) {
        var p = q
        // "Monday, bring the econ calculator"
        if p.course == nil, p.kind == nil, p.rest.isEmpty, !p.note.isEmpty { var inner = Piece(p.note, ""); course(&inner); if let c = inner.course { p.course = c; p.part = inner.part; p.note = Sorter.clean(inner.text) } }
        if p.plural, p.course == nil, said.model == nil, Pattern.find("\\b(?:the|my|all)\\b", in: p.whole) == nil { said.model = p; if p.dated { said.ahead = said.ahead ?? p }; return }
        add(p, head: verbed(p), topic: p.topic, note: p.note)
        // "Page 45, activity two"
        if said.waits, let w = said.pending, let i = made.indices.last {
            said.pending = nil; if made[i].topic.isEmpty, let k = made[i].kind, k.name == (Pattern.find("^(?:\(Speech.chapter)) \\d", in: w.rest) == nil ? .own : .kept) { made[i].topic = w.rest } else { made[i].notes.append(w.rest) }
        }
        if p.plural { said.model = p; for i in made.indices where made[i].turn == turn && made[i].due == nil { made[i].stands = true } }
        said.before = made.last?.due ?? said.before
    }
    // What the deadline is called: from the verb on, or without it when it only says that something is handed in
    private func verbed(_ p: Piece) -> String {
        var t = p.rest; if t.isEmpty, p.study { return "Study" }; let dropped = p.kind == nil || p.kind!.type.isEmpty ? Speech.hand : "\(Speech.hand)|\(Speech.making)"
        if let m = Pattern.find("^(?:\(dropped))\\b\\s*", in: t), m.at.upperBound < t.endIndex {
            // "Submit the certificate to the clinic" keeps its verb
            if Pattern.find("\\bto (?:the|our|my|sir|ma'?am|miss)\\b|^\\w+ \\w+ing (?:the|my|our|an?)\\b", in: t) != nil { return t }
            t.removeSubrange(m.at); return Sorter.clean(t)
        }
        if p.must { return Pattern.swap("^(?:have|be|be having) (?:an? |the )", "", in: t) }
        // From the last article before the type: "my professor said there is a surprise quiz"
        if let k = p.kind, Pattern.find("^(?:\(Speech.deed))\\b", in: t) == nil, let w = Pattern.find(Pattern.words(k.words), in: t) {
            let front = String(t[..<w.at.lowerBound])
            // "She wants us to record a speech"
            if let d = Pattern.find("\\b(?:us|we|i) (?:to |should |must |will )?((?:\(Speech.deed)) .*)$", in: front) { return d.parts[1] + t[w.at.lowerBound...] }
            if let m = Pattern.all("\\b(?:\(Speech.lead)|\(Speech.article)|g[ai]ves? us|gives?|gave|assigned us|having|have)\\s+", in: front).last { t = String(front[m.upperBound...]) + t[w.at.lowerBound...] }
        }
        return t
    }
    private mutating func add(_ p: Piece, like model: Piece? = nil, head: String, topic: String = "", note: String = "") {
        let from = model ?? p; var m = Made(); m.turn = turn; m.touched = turn; m.kind = from.kind; m.word = from.word; m.head = said.group.isEmpty || Pattern.find("\\bgroup \\d", in: head) != nil ? head : "\(said.group) \(head)"; said.group = ""; m.topic = topic; m.joiner = p.joiner
        m.verb = p.must || Pattern.find("^\\s*(?:\(Speech.hand)|\(Speech.making)|\(Speech.deed))\\b", in: p.rest) != nil || p.study
        // "Quiz on vital signs": what comes behind the type is what it is about
        if topic.isEmpty, note.isEmpty, let k = m.kind, k.name != .thing, let w = Pattern.find(Pattern.words(k.words), in: head),
           let r = Pattern.find("^\\s*(?:is\\s+)?(?:(?:on|about|for|from|of|sa|an?|:|-)\\s+(?!\\d)(.+)|((?:\(Speech.chapter)) \\d.*))$", in: String(head[w.at.upperBound...])) { m.topic = Sorter.clean(r.parts[1] + r.parts[2]); m.head = String(head[..<w.at.upperBound]) }
        let others = !p.others.isEmpty ? p.others : p.course == nil && said.framed ? said.others : [], many = !others.isEmpty && Pattern.find("[^s]s$", in: from.word) != nil && !from.plural
        if many { m.word = Sorter.single(from.word); m.head = Pattern.swap(Pattern.words(from.word), m.word, in: m.head) }
        if from.plural { m.head = Pattern.swap("^(?:\\d+|two|three|four|five|six|seven|some|several|a few|both|a couple of)\\s+", "", in: m.head); m.word = Sorter.single(from.word); m.head = m.head.isEmpty || from.course != nil || p.course != nil ? m.word : Pattern.swap(Pattern.words(from.word), m.word, in: m.head) }
        if let c = p.course { m.course = c; m.part = p.part; m.named = true; m.after = p.after; about = c; part = p.part }
        else if !p.part.isEmpty { m.course = about; m.part = p.part; part = p.part; m.named = about != nil }
        else if said.framed || made.last?.turn == turn && !m.verb || m.kind != nil && Pattern.find("^(?:\(Speech.deed))\\b", in: m.head) == nil { m.course = about; m.part = part; m.named = said.framed && about != nil }
        if m.course == nil, let l = made.last, turn - l.turn <= 1, Pattern.find("\\b(?:draft|output|version|revision|copy|copies|half|phase)\\b", in: m.head) != nil { m.course = l.course; m.part = l.part }
        if p.dated { heading = nil }; said.own = p.dated ? said.own + 1 : 0; if said.own > 1 { said.ahead = nil }
        m.take(p); if let model, !m.dated, !m.void { m.due = model.due; m.loose = model.loose }; if let a = said.ahead ?? heading { if !m.dated, !m.void { m.due = a.due; m.loose = a.loose; m.lent = true }; if m.time.isEmpty { m.time = a.time } }
        // "And a quiz too": the same subject on the same day
        else if !m.dated, !m.void, p.again, m.kind != nil, p.course == nil, let l = made.last, l.course == m.course, turn - l.turn == 1 { m.due = said.before }
        if !m.dated, let d = said.instead, p.has("instead") || p.whole.lowercased().contains("instead") { m.due = d }
        if !note.isEmpty { m.notes.append(note); m.slot = .note } else if !m.topic.isEmpty { m.slot = .topic }
        made.append(m); for (c, part) in others { var twin = m; twin.course = c; twin.part = part; twin.named = true; made.append(twin) }
    }
    // In one sentence a day or a subject counts for the others too, when they have none
    private mutating func share(from first: Int) {
        guard first < made.count else { return }; let range = first..<made.count
        for i in range where !made[i].dated && !made[i].void {
            // Not from something she has to do later in the list: "finish the manual, submit the poster on Friday"
            if let j = range.first(where: { $0 > i && made[$0].dated }), !(first..<j).contains(where: { made[$0].dated }), !made[j].verb || range.count == 2 && made[j].joiner.contains("and") { made[i].due = made[j].due; made[i].loose = made[j].loose }
            else if let j = range.last(where: { $0 < i && made[$0].dated }), made[i].kind != nil, !made[i].verb, !made[i].named || made[i].course == made[j].course { made[i].due = made[j].due; made[i].loose = made[j].loose }
        }
        for i in range where !said.headed && !made[i].named && (!made[i].verb || made.indices.contains(i + 1) && made[i].kind != nil && made[i + 1].after && made[i + 1].joiner.contains("and")) && (made[i].kind != nil || !made[i].dated || made[i].lent) { if let j = range.first(where: { $0 > i && made[$0].named }), !(first..<i).contains(where: { made[$0].named }) { made[i].course = made[j].course; if made[i].part.isEmpty { made[i].part = made[j].part } } }
    }
    private static func single(_ s: String) -> String { let t = s.lowercased(); return t == "quizzes" ? "quiz" : t.hasSuffix("ies") ? t.dropLast(3) + "y" : t.hasSuffix("s") && t != "finals" ? String(t.dropLast()) : t }

    // MARK: Writing it down the way her sheet does

    func work(_ m: Made) -> Work {
        var w = Work(title: "", subject: m.course?.name ?? ""); w.term = m.course?.term ?? terms.last?.id ?? 11; w.part = m.part; w.type = m.kind?.type ?? ""
        w.due = m.due; w.loose = m.due == nil ? m.loose : ""; w.time = m.time; if !m.priority.isEmpty { w.priority = m.priority }; if !m.status.isEmpty { w.status = m.status; if w.done { w.doneOn = today } }
        func apart(_ s: String) -> String { Pattern.swap("(?<!\\d)(\\d{1,2}),(?=\\d{1,2}(?!\\d))", "$1, ", in: s) }
        var head = apart(m.head), notes = m.notes.map(apart), topic = apart(m.topic)
        func out(_ p: String) -> String? { guard let r = Pattern.find(p, in: head) else { return nil }; head.removeSubrange(r.at); head = Sorter.clean(head); return r.parts[0].trimmingCharacters(in: CharacterSet(charactersIn: " ,")) }
        // What she would put in the notes column: the room, where it is handed in, how it has to look
        if let room = out("\\b(?:in|at|sa) (?:room |rm\\.? ?|jcr ?|t-)[\\w-]*\\d+") { notes.append(Pattern.swap("^(?:in|at|sa) ", "", in: room)) }
        if let place = out("\\b(?:on|in|via|through|sa|to) (?:the )?(?:moodle|canvas|google classroom|classroom|google drive|drive|zoom|google meet|messenger|teams)\\b") { notes.append(Pattern.swap("^(?:on|in|via|through|sa|to) (?:the )?", "", in: place)) }
        if Pattern.find("\\s(?:is|are|was|were|will be) .*\\b(?:\(m.kind?.words ?? "$^"))\\b", in: head) == nil, let look = out("\\s(?:is|are|was|were|will be) .+$") { notes.append(Pattern.swap("^(?:is|are|was|were|will be) ", "", in: look)) }
        if let form = out("\\s(?:needs? to|has to|have to|should|must) be .+$") { notes.append(Pattern.swap("^.*? be ", "", in: form)) } else if m.kind?.name != .own, let form = out(",? (?:printed|handwritten|typewritten)$") { notes.append(form) }
        switch m.kind?.name {
        case .kept: if !topic.isEmpty { notes.insert((Pattern.find("^(?:the )?(?:\(Speech.chapter)) \\d", in: topic) != nil ? "for " : "coverage: ") + topic, at: 0); topic = "" }
        case .own: head = named(m, head, &topic)
        default: if !topic.isEmpty { head += head.isEmpty ? topic : " about \(topic)" }
        }
        if head.isEmpty { head = m.word.isEmpty ? notes.isEmpty ? "" : notes.removeFirst() : m.word }
        head = Pattern.swap("(?<!\\()\\b(?:on )?pages? (\\d+(?:-\\d+)?)\\b", "(p. $1)", in: head)
        notes.removeAll { Pattern.find("^(?:uploaded|submitted|passed|done|finished)$", in: $0) != nil }
        w.title = m.called.isEmpty ? head.raised.replacingOccurrences(of: ", (p.", with: " (p.").replacingOccurrences(of: ": (p.", with: " (p.") : m.called.raised; w.note = notes.filter { !$0.isEmpty }.joined(separator: "; ")
        return w
    }
    // The type has a column of its own, so the title says what a retdem or a report is about: "Group 2: stress management"
    private func named(_ m: Made, _ head: String, _ topic: inout String) -> String {
        guard let k = m.kind, let w = Pattern.find(Pattern.words(k.words), in: head) else { return head.isEmpty ? topic : head }
        let before = Sorter.clean(String(head[..<w.at.lowerBound])), after = Sorter.clean(Pattern.swap("^\\s*(?:on|about|for|of|:|-)\\s+", "", in: String(head[w.at.upperBound...])))
        // "Project proposal", "activity sheet": one thing, not a type and what it is about
        if topic.isEmpty, Pattern.find("^(?:proposals?|drafts?|sheets?|paper|plan|outline|video|form|title|update|defen[sc]e|slides?|script)$", in: after) != nil { return "\(before) \(m.word) \(after)".trimmingCharacters(in: .whitespaces) }
        if Pattern.find("^presenting$", in: m.word) != nil { return topic.isEmpty ? after.isEmpty ? "Reporting" : after : topic }
        if topic.isEmpty { topic = after } else if !after.isEmpty { topic = "\(after): \(topic)" }
        if topic.isEmpty, let g = Pattern.find("^(group \\d+) (?!\\w+'s)(.+)$", in: before) { return "\(g.parts[1]): \(g.parts[2])" }
        if topic.isEmpty { return before.isEmpty ? m.word : k.type == "Retdem" && Pattern.find("^(?:mock|actual|real|first|second|next|last|final|other|graded|surprise|possible|another)$", in: before) == nil ? before : "\(before) \(m.word)" }
        if Pattern.find("^(?:number )?\\d+\\w?$|^(?:with|by|in|as|after|before)\\b", in: topic) != nil { return "\(before) \(m.word) \(topic)".trimmingCharacters(in: .whitespaces) }
        return before.isEmpty ? topic : k.type == "Retdem" || Pattern.find("^group \\d+$", in: before) != nil ? "\(before): \(topic)" : "\(before) \(m.word): \(topic)"
    }
}
