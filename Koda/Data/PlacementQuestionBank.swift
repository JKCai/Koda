import Foundation

/// Pre-generated placement test questions organized by category and CEFR level.
/// No API calls needed during the placement test.
enum PlacementQuestionBank {

    struct Question: Identifiable {
        let id = UUID()
        let type: QuestionType
        let level: CEFRLevel
        let category: String
        let prompt: String
        let options: [String]       // Empty for fill-in-blank
        let correctAnswer: String
        let explanation: String
        let explanationZh: String

        /// Returns options in a randomised order (stable per question instance).
        var shuffledOptions: [String] {
            options.isEmpty ? [] : options.shuffled()
        }
    }

    enum QuestionType: String {
        case multipleChoice
        case fillInBlank
        case wordToDefinition
    }

    /// Get questions for a specific category and level, shuffled.
    static func questions(for category: String, level: CEFRLevel) -> [Question] {
        let all = allQuestions.filter { $0.category == category && $0.level == level }
        return all.shuffled()
    }

    /// Get questions across all categories at a given level.
    static func questions(at level: CEFRLevel) -> [Question] {
        allQuestions.filter { $0.level == level }.shuffled()
    }

    // MARK: - Question Bank

    private static let allQuestions: [Question] = {
        var q: [Question] = []

        // =====================================================
        // FOOD & COOKING
        // =====================================================

        // B1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B1, category: "food_cooking",
                     prompt: "What does 'simmer' mean in cooking?",
                     options: ["To cook in hot oil quickly", "To heat gently below boiling", "To bake inside a closed oven", "To freeze before you serve"],
                     correctAnswer: "To heat gently below boiling",
                     explanation: "'Simmer' means to cook liquid at a temperature just below boiling, with small bubbles forming slowly.",
                     explanationZh: "Simmer指的是在略低于沸点的温度下加热液体，小气泡缓慢形成。"),

            Question(type: .wordToDefinition, level: .B1, category: "food_cooking",
                     prompt: "Match the word 'chop' to its correct definition:",
                     options: ["To stir food in circles", "To cut food into small pieces", "To spread butter on bread", "To pour liquid over a dish"],
                     correctAnswer: "To cut food into small pieces",
                     explanation: "'Chop' means to cut food into smaller pieces using a knife with quick, firm movements.",
                     explanationZh: "Chop意思是用刀以快速有力的动作把食物切成小块。"),

            Question(type: .fillInBlank, level: .B1, category: "food_cooking",
                     prompt: "You need to _____ the onions before adding them to the soup.",
                     options: [],
                     correctAnswer: "dice",
                     explanation: "'Dice' means to cut food into small cube-shaped pieces, commonly used for onions and vegetables.",
                     explanationZh: "Dice意思是把食物切成小方块，常用于洋葱和蔬菜。"),

            Question(type: .multipleChoice, level: .B1, category: "food_cooking",
                     prompt: "What is a 'colander' used for?",
                     options: ["For draining water from food", "For measuring dry ingredients", "For mixing cake batter evenly", "For slicing vegetables thinly"],
                     correctAnswer: "For draining water from food",
                     explanation: "A colander is a bowl-shaped kitchen tool with holes, used to drain water from pasta, vegetables, etc.",
                     explanationZh: "Colander是一种带孔的碗状厨具，用来把意大利面、蔬菜等的水沥干。"),

            Question(type: .wordToDefinition, level: .B1, category: "food_cooking",
                     prompt: "What does 'grate' mean in cooking?",
                     options: ["To shred food into thin strips", "To pound meat until it's flat", "To boil water very rapidly now", "To blend fruit into a smoothie"],
                     correctAnswer: "To shred food into thin strips",
                     explanation: "'Grate' means to rub food against a grater to produce small shreds, often used for cheese.",
                     explanationZh: "Grate意思是用擦丝器将食物磨成细丝，常用于奶酪。"),
        ])

        // B2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B2, category: "food_cooking",
                     prompt: "What does 'sauté' mean?",
                     options: ["To steam with a tight lid", "To fry quickly in hot oil", "To bake at low temperature", "To simmer in broth slowly"],
                     correctAnswer: "To fry quickly in hot oil",
                     explanation: "'Sauté' comes from French meaning 'to jump'. Food is tossed quickly in a small amount of hot oil.",
                     explanationZh: "Sauté源自法语「跳」的意思。食物在少量热油中快速翻炒。"),

            Question(type: .fillInBlank, level: .B2, category: "food_cooking",
                     prompt: "The recipe says to _____ the meat overnight in a mixture of soy sauce and garlic.",
                     options: [],
                     correctAnswer: "marinate",
                     explanation: "'Marinate' means to soak food in a seasoned liquid to infuse it with flavour before cooking.",
                     explanationZh: "Marinate意思是将食物浸泡在调味液中，在烹饪前使其入味。"),

            Question(type: .wordToDefinition, level: .B2, category: "food_cooking",
                     prompt: "Match the word 'blanch' to its correct definition:",
                     options: ["To boil briefly then ice-bath", "To roast slowly over charcoal", "To dry food in the open air", "To coat food with egg wash"],
                     correctAnswer: "To boil briefly then ice-bath",
                     explanation: "'Blanch' means to plunge food into boiling water briefly, then transfer it to ice water to stop cooking.",
                     explanationZh: "Blanch意思是将食物放入沸水中短暂煮一下，然后立刻放入冰水中停止加热。"),

            Question(type: .multipleChoice, level: .B2, category: "food_cooking",
                     prompt: "What does 'deglaze' a pan mean?",
                     options: ["To add liquid to loosen bits", "To remove all the cooking oil", "To scrub the pan with a brush", "To coat the pan with butter"],
                     correctAnswer: "To add liquid to loosen bits",
                     explanation: "'Deglaze' means to add liquid (wine, stock) to a hot pan to dissolve the browned bits stuck to the bottom.",
                     explanationZh: "Deglaze意思是往热锅里加入液体（酒、高汤）来溶解粘在锅底的焦化物。"),

            Question(type: .multipleChoice, level: .B2, category: "food_cooking",
                     prompt: "What does 'al dente' describe?",
                     options: ["Pasta cooked to be still firm", "Meat that is raw in the centre", "Bread that has a crispy crust", "Soup that has fully thickened"],
                     correctAnswer: "Pasta cooked to be still firm",
                     explanation: "'Al dente' is Italian for 'to the tooth' — pasta cooked so it's tender but still has a slight bite.",
                     explanationZh: "Al dente是意大利语「咬得到」的意思——面条煮到柔软但仍有一点嚼劲。"),
        ])

        // C1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C1, category: "food_cooking",
                     prompt: "What does 'julienne' mean in culinary terms?",
                     options: ["To cut into thin matchstick strips", "To crush garlic into a fine paste", "To fold batter gently with a spoon", "To arrange food neatly on a plate"],
                     correctAnswer: "To cut into thin matchstick strips",
                     explanation: "'Julienne' is a knife technique where vegetables are cut into thin, uniform matchstick-sized strips.",
                     explanationZh: "Julienne是一种刀工技法，将蔬菜切成细长均匀的火柴棍状细丝。"),

            Question(type: .fillInBlank, level: .C1, category: "food_cooking",
                     prompt: "The chef used a _____ to achieve a perfectly smooth custard sauce.",
                     options: [],
                     correctAnswer: "bain-marie",
                     explanation: "A bain-marie (water bath) is used for gentle, indirect heating to prevent curdling or scorching delicate mixtures.",
                     explanationZh: "Bain-marie（水浴法）用于温和的间接加热，防止精细混合物结块或烧焦。"),

            Question(type: .wordToDefinition, level: .C1, category: "food_cooking",
                     prompt: "What does 'emulsify' mean in cooking?",
                     options: ["To blend two unmixable liquids", "To reduce sauce over high heat", "To cure meat with salt and sugar", "To char food with an open flame"],
                     correctAnswer: "To blend two unmixable liquids",
                     explanation: "'Emulsify' means to combine two liquids that don't normally mix (like oil and vinegar) into a stable mixture.",
                     explanationZh: "Emulsify意思是将两种通常不相融的液体（如油和醋）混合成稳定的混合物。"),

            Question(type: .multipleChoice, level: .C1, category: "food_cooking",
                     prompt: "What does 'confit' refer to in cooking?",
                     options: ["To cook slowly in its own fat", "To smoke meat over wood chips", "To ferment vegetables in brine", "To flash-fry at a very high heat"],
                     correctAnswer: "To cook slowly in its own fat",
                     explanation: "'Confit' is a French technique of slowly cooking meat in its own rendered fat, often used for duck legs.",
                     explanationZh: "Confit是一种法式技法，将肉类在其自身油脂中慢煮，常用于鸭腿。"),

            Question(type: .fillInBlank, level: .C1, category: "food_cooking",
                     prompt: "To create a glossy finish on the chocolate, the pastry chef had to _____ it properly.",
                     options: [],
                     correctAnswer: "temper",
                     explanation: "'Temper' chocolate means to heat and cool it carefully so the cocoa butter forms stable crystals, giving a smooth, glossy finish.",
                     explanationZh: "Temper巧克力指的是仔细加热和冷却巧克力，使可可脂形成稳定的结晶，呈现光滑亮泽的效果。"),
        ])

        // C2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C2, category: "food_cooking",
                     prompt: "What is 'sous vide' cooking?",
                     options: ["Vacuum-sealed and cooked in water", "Deep-fried in clarified beef tallow", "Smoked at a low and slow heat", "Pressed between two heated plates"],
                     correctAnswer: "Vacuum-sealed and cooked in water",
                     explanation: "'Sous vide' means 'under vacuum' in French — food is sealed in bags and cooked in precisely controlled water.",
                     explanationZh: "Sous vide在法语中意为「真空之下」——食物被密封在袋中，在精确控温的水中烹饪。"),

            Question(type: .wordToDefinition, level: .C2, category: "food_cooking",
                     prompt: "What does 'chiffonade' mean in culinary practice?",
                     options: ["To slice herbs into fine ribbons", "To whip cream to stiff peaks now", "To char vegetables over direct fire", "To strain sauce through a fine sieve"],
                     correctAnswer: "To slice herbs into fine ribbons",
                     explanation: "'Chiffonade' is a cutting technique where herbs or leaves are rolled and sliced into thin ribbon-like strips.",
                     explanationZh: "Chiffonade是一种切法，将香草或叶片卷起来切成细丝带状的薄条。"),

            Question(type: .fillInBlank, level: .C2, category: "food_cooking",
                     prompt: "The molecular gastronomy technique of _____ turns fruit juice into small caviar-like spheres.",
                     options: [],
                     correctAnswer: "spherification",
                     explanation: "Spherification is a molecular gastronomy technique using sodium alginate and calcium to form gel spheres around liquid.",
                     explanationZh: "Spherification是分子料理技术，利用海藻酸钠和钙在液体外形成凝胶球。"),

            Question(type: .multipleChoice, level: .C2, category: "food_cooking",
                     prompt: "What does 'duxelles' refer to?",
                     options: ["Finely chopped sautéed mushroom mix", "A rich egg-based cream dessert", "A spiced dry rub for grilled lamb", "A cold emulsified butter-based sauce"],
                     correctAnswer: "Finely chopped sautéed mushroom mix",
                     explanation: "'Duxelles' is a finely chopped mixture of mushrooms, shallots, and herbs sautéed in butter, used as a filling or flavour base.",
                     explanationZh: "Duxelles是将蘑菇、葱头和香草切碎后用黄油炒制的混合物，用作馅料或调味底料。"),

            Question(type: .multipleChoice, level: .C2, category: "food_cooking",
                     prompt: "In pastry, what does 'laminate' dough mean?",
                     options: ["To fold butter into dough layers", "To roll dough into thin flat sheets", "To let dough rest in the fridge", "To brush dough with an egg glaze"],
                     correctAnswer: "To fold butter into dough layers",
                     explanation: "Laminating dough involves repeatedly folding butter into dough to create many thin alternating layers, as in croissants.",
                     explanationZh: "Laminate面团是将黄油反复折叠入面团中，形成许多薄的交替层，如制作牛角面包。"),
        ])

        // =====================================================
        // SOCIAL & SMALL TALK
        // =====================================================

        // B1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B1, category: "social_talk",
                     prompt: "What does 'catch up' mean in a social context?",
                     options: ["To exchange recent personal news", "To arrive late to a gathering", "To leave an event very early", "To forget someone's full name"],
                     correctAnswer: "To exchange recent personal news",
                     explanation: "'Catch up' means to share what's been happening in each other's lives since you last met.",
                     explanationZh: "Catch up意思是分享自上次见面以来彼此生活中发生的事情。"),

            Question(type: .fillInBlank, level: .B1, category: "social_talk",
                     prompt: "It was nice meeting you. Let's keep in _____.",
                     options: [],
                     correctAnswer: "touch",
                     explanation: "'Keep in touch' is a common phrase meaning to stay in contact with someone.",
                     explanationZh: "Keep in touch是一个常用短语，意思是与某人保持联系。"),

            Question(type: .wordToDefinition, level: .B1, category: "social_talk",
                     prompt: "What does 'small talk' refer to?",
                     options: ["Light casual polite conversation", "A serious private heart-to-heart", "A brief formal public speech", "A whispered secret between friends"],
                     correctAnswer: "Light casual polite conversation",
                     explanation: "'Small talk' is casual conversation about unimportant or non-controversial topics, often between acquaintances.",
                     explanationZh: "Small talk是关于不重要或无争议话题的闲聊，通常发生在熟人之间。"),

            Question(type: .multipleChoice, level: .B1, category: "social_talk",
                     prompt: "What does 'How's it going?' expect as a reply?",
                     options: ["A brief casual positive response", "A detailed list of your problems", "An exact description of your route", "A formal introduction of yourself"],
                     correctAnswer: "A brief casual positive response",
                     explanation: "'How's it going?' is a casual greeting, and the expected response is something brief like 'Good, thanks!'",
                     explanationZh: "'How's it going?'是一种随意的问候，期望的回答是简短的，比如'Good, thanks!'。"),

            Question(type: .multipleChoice, level: .B1, category: "social_talk",
                     prompt: "What does 'hang out' mean?",
                     options: ["To spend casual time together", "To argue about a small thing", "To work overtime at the office", "To exercise at the local gym"],
                     correctAnswer: "To spend casual time together",
                     explanation: "'Hang out' means to spend time relaxing with friends without any particular plan.",
                     explanationZh: "Hang out意思是和朋友在一起放松地度过时间，没有特定的计划。"),
        ])

        // B2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B2, category: "social_talk",
                     prompt: "What does 'break the ice' mean?",
                     options: ["To ease tension in a new group", "To cancel plans at the last minute", "To reveal an uncomfortable secret", "To change the subject of a talk"],
                     correctAnswer: "To ease tension in a new group",
                     explanation: "'Break the ice' means to do or say something to relieve tension or awkwardness when meeting new people.",
                     explanationZh: "Break the ice意思是在与新人见面时做或说一些事情来缓解紧张或尴尬。"),

            Question(type: .fillInBlank, level: .B2, category: "social_talk",
                     prompt: "She's very good at reading between the _____ when people talk.",
                     options: [],
                     correctAnswer: "lines",
                     explanation: "'Read between the lines' means to understand the hidden or implied meaning behind what someone says.",
                     explanationZh: "Read between the lines意思是理解别人话语背后隐含的或暗示的意思。"),

            Question(type: .wordToDefinition, level: .B2, category: "social_talk",
                     prompt: "What does 'hit it off' mean?",
                     options: ["To get along instantly with someone", "To accidentally offend a new person", "To forget to reply to a message", "To disagree on an important topic"],
                     correctAnswer: "To get along instantly with someone",
                     explanation: "'Hit it off' means to quickly form a good relationship with someone you just met.",
                     explanationZh: "Hit it off意思是与刚认识的人很快建立良好的关系。"),

            Question(type: .multipleChoice, level: .B2, category: "social_talk",
                     prompt: "What does 'networking' mean in a professional context?",
                     options: ["Building useful professional contacts", "Repairing your home Wi-Fi router", "Sending mass emails to strangers", "Posting personal photos on social media"],
                     correctAnswer: "Building useful professional contacts",
                     explanation: "'Networking' means making connections with people in your industry to exchange information and develop professional relationships.",
                     explanationZh: "Networking意思是与行业内的人建立联系，交换信息并发展职业关系。"),

            Question(type: .multipleChoice, level: .B2, category: "social_talk",
                     prompt: "What does it mean to 'make a good impression'?",
                     options: ["To create a positive first image", "To dress in expensive brand clothing", "To speak very loudly and clearly", "To memorise someone's full biography"],
                     correctAnswer: "To create a positive first image",
                     explanation: "'Make a good impression' means to present yourself in a way that others think positively of you.",
                     explanationZh: "Make a good impression意思是以让别人对你产生好感的方式展示自己。"),
        ])

        // C1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C1, category: "social_talk",
                     prompt: "What does 'a backhanded compliment' mean?",
                     options: ["A remark that seems nice but insults", "A sincere and heartfelt expression now", "A joke that nobody really understood", "A greeting used in formal settings"],
                     correctAnswer: "A remark that seems nice but insults",
                     explanation: "A backhanded compliment is a comment that appears to be praise but actually contains a hidden insult or criticism.",
                     explanationZh: "Backhanded compliment指看似赞美但实际上包含隐藏的侮辱或批评的评语。"),

            Question(type: .fillInBlank, level: .C1, category: "social_talk",
                     prompt: "He tends to _____ around the bush instead of saying what he really means.",
                     options: [],
                     correctAnswer: "beat",
                     explanation: "'Beat around the bush' means to avoid speaking directly about a topic, often to avoid discomfort.",
                     explanationZh: "Beat around the bush意思是避免直接谈论话题，通常是为了避免不适。"),

            Question(type: .wordToDefinition, level: .C1, category: "social_talk",
                     prompt: "What does 'rapport' mean in social interaction?",
                     options: ["A close and harmonious relationship", "A formal written business agreement", "A public disagreement between rivals", "A period of awkward total silence"],
                     correctAnswer: "A close and harmonious relationship",
                     explanation: "'Rapport' refers to a close, harmonious relationship built on mutual understanding and trust.",
                     explanationZh: "Rapport指建立在相互理解和信任之上的亲密和谐的关系。"),

            Question(type: .multipleChoice, level: .C1, category: "social_talk",
                     prompt: "What does 'read the room' mean?",
                     options: ["To sense the group's current mood", "To inspect every corner carefully now", "To count how many people are present", "To look for hidden cameras or devices"],
                     correctAnswer: "To sense the group's current mood",
                     explanation: "'Read the room' means to be aware of and sensitive to the general mood or attitude of the people around you.",
                     explanationZh: "Read the room意思是察觉并敏感地感受周围人的整体情绪或态度。"),

            Question(type: .multipleChoice, level: .C1, category: "social_talk",
                     prompt: "What does 'play devil's advocate' mean?",
                     options: ["To argue the opposing side on purpose", "To spread false rumours about a friend", "To avoid all conflict in a discussion", "To pretend you agree with everyone now"],
                     correctAnswer: "To argue the opposing side on purpose",
                     explanation: "'Play devil's advocate' means to intentionally argue the opposite position to provoke deeper discussion.",
                     explanationZh: "Play devil's advocate意思是故意持反对意见以激发更深入的讨论。"),
        ])

        // C2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C2, category: "social_talk",
                     prompt: "What does 'social capital' refer to?",
                     options: ["Value gained from social connections", "Money spent at social events yearly", "The main city for cultural events", "Physical assets shared among friends"],
                     correctAnswer: "Value gained from social connections",
                     explanation: "'Social capital' refers to the networks, relationships, and norms that enable collective action and mutual benefit.",
                     explanationZh: "Social capital指的是促成集体行动和互利的人际网络、关系和规范。"),

            Question(type: .fillInBlank, level: .C2, category: "social_talk",
                     prompt: "His ability to _____ effortlessly between formal and casual registers impressed everyone.",
                     options: [],
                     correctAnswer: "code-switch",
                     explanation: "'Code-switch' means to alternate between two or more languages or communication styles depending on the social context.",
                     explanationZh: "Code-switch意思是根据社交场合在两种或多种语言或沟通风格之间切换。"),

            Question(type: .wordToDefinition, level: .C2, category: "social_talk",
                     prompt: "What does 'phatic communication' refer to?",
                     options: ["Speech for social bonding not info", "A formal debate with strict rules", "Written communication between nations", "A type of nonverbal hand gesture"],
                     correctAnswer: "Speech for social bonding not info",
                     explanation: "'Phatic communication' is language used for social purposes rather than conveying information — greetings, pleasantries, etc.",
                     explanationZh: "Phatic communication指用于社交目的而非传递信息的语言——问候、寒暄等。"),

            Question(type: .multipleChoice, level: .C2, category: "social_talk",
                     prompt: "What does 'conversational implicature' mean?",
                     options: ["Meaning implied but never stated directly", "A rule that forbids interrupting others", "The act of summarising a discussion now", "A formal apology for a misunderstanding"],
                     correctAnswer: "Meaning implied but never stated directly",
                     explanation: "'Conversational implicature' is what a speaker suggests or implies beyond the literal meaning of their words.",
                     explanationZh: "Conversational implicature是说话者在字面意思之外暗示或隐含的意思。"),

            Question(type: .multipleChoice, level: .C2, category: "social_talk",
                     prompt: "What is 'pragmatic competence' in language use?",
                     options: ["Knowing how to use language in context", "Having a large advanced vocabulary bank", "Being able to speak without any accent", "Writing with perfect grammar every time"],
                     correctAnswer: "Knowing how to use language in context",
                     explanation: "'Pragmatic competence' is the ability to use language appropriately in different social situations and cultural contexts.",
                     explanationZh: "Pragmatic competence是在不同社交场合和文化语境中恰当使用语言的能力。"),
        ])

        // =====================================================
        // HOME & DIY
        // =====================================================

        // B1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B1, category: "home_diy",
                     prompt: "What is a 'screwdriver' used for?",
                     options: ["To tighten or loosen screws", "To measure distances on a wall", "To cut pieces of thin wood", "To mix different paint colours"],
                     correctAnswer: "To tighten or loosen screws",
                     explanation: "A screwdriver is a hand tool with a shaped tip used to turn screws in or out of surfaces.",
                     explanationZh: "Screwdriver（螺丝刀）是一种手动工具，有特定形状的头部，用于拧入或拧出螺丝。"),

            Question(type: .fillInBlank, level: .B1, category: "home_diy",
                     prompt: "I need to _____ a hole in the wall before I can put in the shelf bracket.",
                     options: [],
                     correctAnswer: "drill",
                     explanation: "'Drill' means to make a hole in a hard surface using a power tool called a drill.",
                     explanationZh: "Drill意思是用电钻在坚硬的表面上打孔。"),

            Question(type: .wordToDefinition, level: .B1, category: "home_diy",
                     prompt: "What does 'plumbing' refer to?",
                     options: ["The system of water pipes inside", "The electrical wiring in a house", "The wooden frame of a building", "The roof tiles covering the top"],
                     correctAnswer: "The system of water pipes inside",
                     explanation: "'Plumbing' refers to the system of pipes, tanks, and fittings that supply water and remove waste in a building.",
                     explanationZh: "Plumbing指建筑物中供水和排水的管道、水箱和配件系统。"),

            Question(type: .multipleChoice, level: .B1, category: "home_diy",
                     prompt: "What does 'sand down' mean in DIY?",
                     options: ["To smooth a surface with sandpaper", "To fill cracks using wet cement", "To paint a wall with a roller", "To remove old wallpaper by hand"],
                     correctAnswer: "To smooth a surface with sandpaper",
                     explanation: "'Sand down' means to rub a surface with sandpaper to make it smooth, often before painting.",
                     explanationZh: "Sand down意思是用砂纸打磨表面使其光滑，通常在刷漆之前进行。"),

            Question(type: .multipleChoice, level: .B1, category: "home_diy",
                     prompt: "What is a 'spirit level' used for?",
                     options: ["To check if something is straight", "To test the strength of materials", "To measure the room temperature", "To detect gas leaks in the wall"],
                     correctAnswer: "To check if something is straight",
                     explanation: "A spirit level is a tool with a bubble in liquid, used to check whether a surface is perfectly horizontal or vertical.",
                     explanationZh: "Spirit level（水平仪）是一种液体中有气泡的工具，用来检查表面是否完全水平或垂直。"),
        ])

        // B2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B2, category: "home_diy",
                     prompt: "What does 'caulk' mean in home repair?",
                     options: ["To seal gaps with flexible filler", "To replace broken window glass panes", "To repaint a wall a different colour", "To reinforce a weak wooden beam"],
                     correctAnswer: "To seal gaps with flexible filler",
                     explanation: "'Caulk' means to apply a waterproof sealant material to fill gaps or cracks around windows, bathtubs, etc.",
                     explanationZh: "Caulk意思是涂抹防水密封材料来填补窗户、浴缸等周围的缝隙或裂缝。"),

            Question(type: .fillInBlank, level: .B2, category: "home_diy",
                     prompt: "Before painting the wall, you should apply a coat of _____ first.",
                     options: [],
                     correctAnswer: "primer",
                     explanation: "'Primer' is a preparatory coating applied before paint to help it adhere better and last longer.",
                     explanationZh: "Primer（底漆）是在刷漆前涂的预备涂层，帮助油漆更好地附着并更持久。"),

            Question(type: .wordToDefinition, level: .B2, category: "home_diy",
                     prompt: "What does 'grouting' refer to?",
                     options: ["Filling spaces between wall tiles", "Cutting wood into custom shapes now", "Connecting electrical wires together", "Hanging picture frames on a wall"],
                     correctAnswer: "Filling spaces between wall tiles",
                     explanation: "'Grouting' is the process of filling the gaps between tiles with a cement-based paste to seal and finish the surface.",
                     explanationZh: "Grouting是用水泥基浆料填充瓷砖之间缝隙的过程，以密封和完善表面。"),

            Question(type: .multipleChoice, level: .B2, category: "home_diy",
                     prompt: "What is a 'stud finder' used for?",
                     options: ["To locate wood beams in a wall", "To find underground water pipes now", "To detect mould behind the plaster", "To measure wall thickness very precisely"],
                     correctAnswer: "To locate wood beams in a wall",
                     explanation: "A stud finder is an electronic tool that detects the wooden framing studs behind drywall, essential for secure mounting.",
                     explanationZh: "Stud finder是一种电子工具，用于探测石膏板后面的木质龙骨，安全挂载时必不可少。"),

            Question(type: .multipleChoice, level: .B2, category: "home_diy",
                     prompt: "What does 'strip' mean in the context of refinishing furniture?",
                     options: ["To remove old paint or varnish", "To add a protective clear coat layer", "To disassemble the piece completely", "To stain the wood a darker shade"],
                     correctAnswer: "To remove old paint or varnish",
                     explanation: "'Strip' in refinishing means to remove old paint, varnish, or finish from a surface, usually with chemicals or sanding.",
                     explanationZh: "在翻新家具的语境中，strip意思是去除表面的旧漆、清漆或涂层，通常使用化学品或打磨。"),
        ])

        // C1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C1, category: "home_diy",
                     prompt: "What is a 'load-bearing wall'?",
                     options: ["A wall supporting structural weight", "A wall made of reinforced concrete", "A wall that blocks sound transfer", "A wall with built-in storage space"],
                     correctAnswer: "A wall supporting structural weight",
                     explanation: "A load-bearing wall supports the weight of the structure above it and cannot be removed without alternative support.",
                     explanationZh: "承重墙支撑着上方结构的重量，不能在没有替代支撑的情况下拆除。"),

            Question(type: .fillInBlank, level: .C1, category: "home_diy",
                     prompt: "The contractor recommended adding _____ in the attic to reduce heating costs.",
                     options: [],
                     correctAnswer: "insulation",
                     explanation: "'Insulation' is material used to prevent heat loss or gain, commonly installed in walls, attics, and floors.",
                     explanationZh: "Insulation（隔热材料）是用来防止热量散失或进入的材料，通常安装在墙壁、阁楼和地板中。"),

            Question(type: .wordToDefinition, level: .C1, category: "home_diy",
                     prompt: "What does 'repoint' mean in masonry work?",
                     options: ["To renew mortar between the bricks", "To replace damaged bricks entirely now", "To apply waterproof paint on a wall", "To add a decorative stone outer layer"],
                     correctAnswer: "To renew mortar between the bricks",
                     explanation: "'Repoint' means to repair the mortar joints between bricks or stones by removing old mortar and applying new.",
                     explanationZh: "Repoint意思是通过去除旧砂浆并涂上新砂浆来修补砖石之间的灰缝。"),

            Question(type: .multipleChoice, level: .C1, category: "home_diy",
                     prompt: "What does 'R-value' measure in building materials?",
                     options: ["The material's heat resistance level", "The material's weight per square metre", "The material's moisture absorption rate", "The material's fire safety class rating"],
                     correctAnswer: "The material's heat resistance level",
                     explanation: "R-value measures how well a building material resists heat flow — the higher the R-value, the better the insulation.",
                     explanationZh: "R值衡量建筑材料抵抗热流的能力——R值越高，隔热效果越好。"),

            Question(type: .multipleChoice, level: .C1, category: "home_diy",
                     prompt: "What is 'tongue and groove' joinery?",
                     options: ["Boards that interlock edge to edge", "Nails hammered at forty-five degrees", "Metal brackets holding wood in place", "Glue applied between stacked wood layers"],
                     correctAnswer: "Boards that interlock edge to edge",
                     explanation: "Tongue and groove is a joinery method where one board has a protruding ridge that fits into a slot on the next board.",
                     explanationZh: "Tongue and groove是一种接合方式，一块板上的凸起嵌入相邻板上的凹槽中。"),
        ])

        // C2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C2, category: "home_diy",
                     prompt: "What does 'thermal bridging' refer to in construction?",
                     options: ["Heat escaping through weak spots now", "Adding extra insulation to the attic", "Connecting two heating systems together", "Blocking sunlight with reflective glass"],
                     correctAnswer: "Heat escaping through weak spots now",
                     explanation: "'Thermal bridging' occurs when heat bypasses insulation through a more conductive material, reducing energy efficiency.",
                     explanationZh: "Thermal bridging是指热量通过导热性更强的材料绕过隔热层逸出，降低能效。"),

            Question(type: .fillInBlank, level: .C2, category: "home_diy",
                     prompt: "The architect specified a _____ membrane beneath the slab to prevent moisture from rising.",
                     options: [],
                     correctAnswer: "vapour barrier",
                     explanation: "A vapour barrier is a material that resists the diffusion of moisture through walls, floors, and ceilings.",
                     explanationZh: "Vapour barrier（防潮层）是一种阻止水分通过墙壁、地板和天花板扩散的材料。"),

            Question(type: .wordToDefinition, level: .C2, category: "home_diy",
                     prompt: "What does 'efflorescence' mean on masonry?",
                     options: ["White salt deposits on the surface", "Green moss growing between the bricks", "Small cracks caused by frost damage", "Dark stains from water penetration now"],
                     correctAnswer: "White salt deposits on the surface",
                     explanation: "'Efflorescence' is a white crystalline deposit of salts that forms on masonry when water evaporates from the surface.",
                     explanationZh: "Efflorescence是水从砌体表面蒸发时形成的白色盐结晶沉积物。"),

            Question(type: .multipleChoice, level: .C2, category: "home_diy",
                     prompt: "What is 'passive house' (Passivhaus) design?",
                     options: ["Ultra-low energy building standard now", "A house powered only by solar panels", "A home built from recycled materials", "A design using only natural lighting"],
                     correctAnswer: "Ultra-low energy building standard now",
                     explanation: "Passivhaus is a rigorous building standard for energy efficiency, achieving ultra-low energy use through superior insulation and airtightness.",
                     explanationZh: "Passivhaus是一种严格的建筑节能标准，通过卓越的隔热和气密性实现超低能耗。"),

            Question(type: .multipleChoice, level: .C2, category: "home_diy",
                     prompt: "What does 'kerf' mean in woodworking?",
                     options: ["The width of a cut made by a saw", "The grain direction inside the wood", "A joint where two boards overlap now", "The smooth finish after final sanding"],
                     correctAnswer: "The width of a cut made by a saw",
                     explanation: "'Kerf' refers to the slot or width of material removed by a saw blade during cutting.",
                     explanationZh: "Kerf指的是锯片在切割过程中去除的材料的宽度或切缝。"),
        ])

        // =====================================================
        // SHOPPING
        // =====================================================

        // B1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B1, category: "shopping",
                     prompt: "What does 'on sale' mean?",
                     options: ["Available at a reduced price now", "Only sold in limited quantities", "Brand new and just released today", "Reserved for members of the store"],
                     correctAnswer: "Available at a reduced price now",
                     explanation: "'On sale' means an item is being offered at a lower price than usual, typically as a promotion.",
                     explanationZh: "On sale意思是商品以低于平时的价格出售，通常是促销活动。"),

            Question(type: .fillInBlank, level: .B1, category: "shopping",
                     prompt: "Excuse me, can I try this on? Where is the _____ room?",
                     options: [],
                     correctAnswer: "fitting",
                     explanation: "A 'fitting room' (also called 'changing room') is where you try on clothes in a shop.",
                     explanationZh: "Fitting room（试衣间）是在商店里试穿衣服的地方。"),

            Question(type: .wordToDefinition, level: .B1, category: "shopping",
                     prompt: "What does 'receipt' mean?",
                     options: ["A paper proof of your purchase", "A card used for making payments", "A list of items still available", "A coupon that gives a discount"],
                     correctAnswer: "A paper proof of your purchase",
                     explanation: "A 'receipt' is a written or printed slip that proves you paid for an item, showing the price and date.",
                     explanationZh: "Receipt（收据）是证明你购买了某件商品的纸质凭证，显示价格和日期。"),

            Question(type: .multipleChoice, level: .B1, category: "shopping",
                     prompt: "What does 'refund' mean?",
                     options: ["To get your money back fully", "To exchange for a different size", "To pay extra for gift wrapping", "To add a product to your cart"],
                     correctAnswer: "To get your money back fully",
                     explanation: "A 'refund' means returning money to a customer, usually because they returned a product.",
                     explanationZh: "Refund意思是退钱给顾客，通常是因为他们退回了商品。"),

            Question(type: .multipleChoice, level: .B1, category: "shopping",
                     prompt: "What does 'browse' mean when shopping?",
                     options: ["To look around without buying yet", "To buy everything you can see", "To compare prices at two stores", "To wait in line at the checkout"],
                     correctAnswer: "To look around without buying yet",
                     explanation: "'Browse' means to look at goods in a shop casually without a definite intention to buy.",
                     explanationZh: "Browse意思是在商店里随意看看商品，没有明确的购买意图。"),
        ])

        // B2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B2, category: "shopping",
                     prompt: "What does 'impulse purchase' mean?",
                     options: ["An unplanned buy made on the spot", "A gift bought for a special occasion", "A bulk order at wholesale prices now", "A purchase made with a store credit"],
                     correctAnswer: "An unplanned buy made on the spot",
                     explanation: "An 'impulse purchase' is something you buy suddenly without having planned to, often triggered by seeing it in a store.",
                     explanationZh: "Impulse purchase指的是没有事先计划而突然购买的东西，通常是在店里看到后触发的。"),

            Question(type: .fillInBlank, level: .B2, category: "shopping",
                     prompt: "This store has a generous return _____, so you can bring it back within 30 days.",
                     options: [],
                     correctAnswer: "policy",
                     explanation: "A 'return policy' is the rules a store sets about how, when, and under what conditions customers can return items.",
                     explanationZh: "Return policy（退货政策）是商店设定的关于顾客如何、何时以及在什么条件下可以退货的规则。"),

            Question(type: .wordToDefinition, level: .B2, category: "shopping",
                     prompt: "What does 'markup' mean in retail?",
                     options: ["The added amount above the cost price", "The discount given to loyal customers", "The tax charged on luxury goods now", "The fee for international shipping today"],
                     correctAnswer: "The added amount above the cost price",
                     explanation: "'Markup' is the difference between the cost of an item and its selling price, representing the retailer's profit margin.",
                     explanationZh: "Markup是商品成本与售价之间的差额，代表零售商的利润空间。"),

            Question(type: .multipleChoice, level: .B2, category: "shopping",
                     prompt: "What does 'haggle' mean?",
                     options: ["To negotiate the price with a seller", "To inspect a product before buying", "To wait for a seasonal sale event", "To compare different brands of goods"],
                     correctAnswer: "To negotiate the price with a seller",
                     explanation: "'Haggle' means to argue or bargain with someone, especially about the price of something.",
                     explanationZh: "Haggle意思是与某人争论或讨价还价，尤其是关于某样东西的价格。"),

            Question(type: .multipleChoice, level: .B2, category: "shopping",
                     prompt: "What does 'out of stock' mean?",
                     options: ["Currently unavailable for purchase now", "Displayed but not yet officially sold", "Sold only at the original location", "Offered free with another purchase now"],
                     correctAnswer: "Currently unavailable for purchase now",
                     explanation: "'Out of stock' means the item is temporarily unavailable because the store has sold all its inventory.",
                     explanationZh: "Out of stock意思是商品暂时缺货，因为店里已经售完了所有库存。"),
        ])

        // C1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C1, category: "shopping",
                     prompt: "What is 'planned obsolescence'?",
                     options: ["Designing products to become outdated", "Scheduling regular maintenance for goods", "Stocking seasonal items all year round", "Offering extended warranty at a discount"],
                     correctAnswer: "Designing products to become outdated",
                     explanation: "'Planned obsolescence' is a business strategy of deliberately designing products to have a limited lifespan to drive repeat purchases.",
                     explanationZh: "Planned obsolescence是一种商业策略，故意将产品设计为有限使用寿命以推动重复购买。"),

            Question(type: .fillInBlank, level: .C1, category: "shopping",
                     prompt: "The company uses _____ pricing: setting a product at $9.99 instead of $10 to seem cheaper.",
                     options: [],
                     correctAnswer: "psychological",
                     explanation: "'Psychological pricing' uses specific price points (like $9.99) to make products appear cheaper than they really are.",
                     explanationZh: "Psychological pricing（心理定价）使用特定价格点（如9.99美元）让商品看起来比实际便宜。"),

            Question(type: .wordToDefinition, level: .C1, category: "shopping",
                     prompt: "What does 'buyer's remorse' mean?",
                     options: ["Regret felt after making a purchase", "Excitement before a big shopping trip", "Anger caused by poor customer service", "Relief when finding a great bargain"],
                     correctAnswer: "Regret felt after making a purchase",
                     explanation: "'Buyer's remorse' is a feeling of regret or anxiety after making a purchase, especially an expensive or unnecessary one.",
                     explanationZh: "Buyer's remorse是购买后产生的后悔或焦虑感，尤其是在买了昂贵或不必要的东西之后。"),

            Question(type: .multipleChoice, level: .C1, category: "shopping",
                     prompt: "What does 'loss leader' mean in retail strategy?",
                     options: ["An item sold below cost to attract people", "A product that consistently loses money now", "The worst-selling item in the store today", "A brand that is leaving the local market"],
                     correctAnswer: "An item sold below cost to attract people",
                     explanation: "A 'loss leader' is a product sold at a loss to attract customers who will then buy other, more profitable items.",
                     explanationZh: "Loss leader是以亏损价格出售的商品，目的是吸引顾客购买其他利润更高的产品。"),

            Question(type: .multipleChoice, level: .C1, category: "shopping",
                     prompt: "What does 'bespoke' mean when describing a product?",
                     options: ["Custom-made to individual order specs", "Produced in limited edition batches now", "Imported from a foreign luxury brand", "Handmade using traditional craft methods"],
                     correctAnswer: "Custom-made to individual order specs",
                     explanation: "'Bespoke' means made to order according to the buyer's specific requirements, originally from tailoring.",
                     explanationZh: "Bespoke意为按照买家的具体要求定制，最初来自裁缝行业。"),
        ])

        // C2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C2, category: "shopping",
                     prompt: "What does 'Veblen good' mean in economics?",
                     options: ["A product desired more as price rises", "A basic necessity with stable demand now", "A good that becomes cheaper over time", "A product only sold in auction houses"],
                     correctAnswer: "A product desired more as price rises",
                     explanation: "A 'Veblen good' defies normal demand rules — its desirability increases as its price rises, due to its status symbol value.",
                     explanationZh: "Veblen good违反了正常的需求规律——由于其地位象征价值，价格越高需求反而越大。"),

            Question(type: .fillInBlank, level: .C2, category: "shopping",
                     prompt: "The retailer used _____ anchoring by placing the expensive item first so others seemed cheap.",
                     options: [],
                     correctAnswer: "price",
                     explanation: "'Price anchoring' is a cognitive bias strategy where showing a high price first makes subsequent prices seem more reasonable.",
                     explanationZh: "Price anchoring（价格锚定）是一种认知偏差策略，先展示高价使后续价格显得更合理。"),

            Question(type: .wordToDefinition, level: .C2, category: "shopping",
                     prompt: "What does 'shrinkflation' mean?",
                     options: ["Reducing product size but keeping price", "Lowering prices during a slow economy", "Offering bulk discounts for large orders", "Inflating package size with more filling"],
                     correctAnswer: "Reducing product size but keeping price",
                     explanation: "'Shrinkflation' is when manufacturers reduce the size or quantity of a product while maintaining the same price.",
                     explanationZh: "Shrinkflation是指制造商在保持价格不变的情况下减少产品的尺寸或数量。"),

            Question(type: .multipleChoice, level: .C2, category: "shopping",
                     prompt: "What is 'dynamic pricing'?",
                     options: ["Prices that change based on demand now", "A fixed discount for returning customers", "A yearly price increase due to inflation", "Prices set by government regulation only"],
                     correctAnswer: "Prices that change based on demand now",
                     explanation: "'Dynamic pricing' is a strategy where prices fluctuate in real time based on demand, competition, and other market factors.",
                     explanationZh: "Dynamic pricing（动态定价）是一种价格根据需求、竞争和其他市场因素实时波动的策略。"),

            Question(type: .multipleChoice, level: .C2, category: "shopping",
                     prompt: "What does 'conspicuous consumption' mean?",
                     options: ["Buying luxury goods to display wealth", "Purchasing only essential daily items now", "Shopping anonymously to avoid attention", "Donating surplus goods to those in need"],
                     correctAnswer: "Buying luxury goods to display wealth",
                     explanation: "'Conspicuous consumption' is the act of buying expensive items primarily to publicly display wealth and social status.",
                     explanationZh: "Conspicuous consumption指购买昂贵物品主要是为了公开展示财富和社会地位。"),
        ])

        // =====================================================
        // SPORTS
        // =====================================================

        // B1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B1, category: "sports",
                     prompt: "What does 'warm up' mean before exercise?",
                     options: ["To do light moves to prepare the body", "To put on extra layers of clothing now", "To drink hot beverages before a match", "To sit in a sauna for ten full minutes"],
                     correctAnswer: "To do light moves to prepare the body",
                     explanation: "'Warm up' means to do gentle exercises to prepare your body for more intense physical activity.",
                     explanationZh: "Warm up意思是做轻柔的运动来为更高强度的体力活动做准备。"),

            Question(type: .fillInBlank, level: .B1, category: "sports",
                     prompt: "The football match ended in a _____, with both teams scoring two goals each.",
                     options: [],
                     correctAnswer: "draw",
                     explanation: "A 'draw' (or 'tie') in sports means both teams finished with the same score.",
                     explanationZh: "Draw（平局）在体育中意思是两队以相同的比分结束比赛。"),

            Question(type: .wordToDefinition, level: .B1, category: "sports",
                     prompt: "What does 'referee' mean in sports?",
                     options: ["The official who enforces the rules", "The player who scores the most points", "The coach who trains the whole team", "The fan who cheers from the stands"],
                     correctAnswer: "The official who enforces the rules",
                     explanation: "A 'referee' is the person who watches a game and makes sure players follow the rules.",
                     explanationZh: "Referee（裁判）是监督比赛并确保球员遵守规则的人。"),

            Question(type: .multipleChoice, level: .B1, category: "sports",
                     prompt: "What does 'sprint' mean?",
                     options: ["To run at top speed for a distance", "To jog slowly around the full track", "To stretch your legs before a game", "To walk briskly to save your energy"],
                     correctAnswer: "To run at top speed for a distance",
                     explanation: "'Sprint' means to run as fast as you can over a short distance.",
                     explanationZh: "Sprint意思是在短距离内尽全力跑。"),

            Question(type: .multipleChoice, level: .B1, category: "sports",
                     prompt: "What does 'foul' mean in sports?",
                     options: ["An action that breaks the game rules", "A successful goal or scoring a point", "A timeout requested by the full team", "A strategy used to win the full game"],
                     correctAnswer: "An action that breaks the game rules",
                     explanation: "A 'foul' is an action by a player that violates the rules of the sport.",
                     explanationZh: "Foul（犯规）是球员违反体育规则的行为。"),
        ])

        // B2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B2, category: "sports",
                     prompt: "What does 'seed' mean in a tournament?",
                     options: ["A player's rank before the event starts", "The ball used in the opening game now", "The prize money for the overall winner", "The venue chosen for the grand final"],
                     correctAnswer: "A player's rank before the event starts",
                     explanation: "In tournaments, a 'seed' is a ranking given to players or teams to determine their placement in the draw.",
                     explanationZh: "在锦标赛中，seed（种子排名）是给予球员或球队的排名，以确定他们在赛程表中的位置。"),

            Question(type: .fillInBlank, level: .B2, category: "sports",
                     prompt: "The runner pulled her _____ and had to withdraw from the race.",
                     options: [],
                     correctAnswer: "hamstring",
                     explanation: "The 'hamstring' is the group of muscles at the back of the thigh, commonly injured in running sports.",
                     explanationZh: "Hamstring（腘绳肌）是大腿后侧的肌肉群，在跑步运动中容易受伤。"),

            Question(type: .wordToDefinition, level: .B2, category: "sports",
                     prompt: "What does 'stamina' mean?",
                     options: ["The ability to sustain long effort", "The speed reached in a short burst", "The flexibility of joints and muscles", "The strength to lift heavy weights now"],
                     correctAnswer: "The ability to sustain long effort",
                     explanation: "'Stamina' is the ability to maintain prolonged physical or mental effort without getting tired.",
                     explanationZh: "Stamina（耐力）是在不疲劳的情况下保持长时间体力或脑力活动的能力。"),

            Question(type: .multipleChoice, level: .B2, category: "sports",
                     prompt: "What does 'hat-trick' mean in football?",
                     options: ["Three goals scored by one player", "A clever move that fools the goalie", "Three consecutive wins by the same team", "A penalty kick taken from the centre spot"],
                     correctAnswer: "Three goals scored by one player",
                     explanation: "A 'hat-trick' in football means one player scores three goals in a single match.",
                     explanationZh: "在足球中，hat-trick意思是一名球员在单场比赛中进了三个球。"),

            Question(type: .multipleChoice, level: .B2, category: "sports",
                     prompt: "What does 'underdog' mean in sports?",
                     options: ["The team expected to lose the match", "The player with the lowest salary now", "The newest member added to the squad", "The substitute sitting on the full bench"],
                     correctAnswer: "The team expected to lose the match",
                     explanation: "An 'underdog' is the team or competitor considered least likely to win.",
                     explanationZh: "Underdog指被认为最不可能获胜的队伍或选手。"),
        ])

        // C1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C1, category: "sports",
                     prompt: "What does 'periodisation' mean in sports training?",
                     options: ["Dividing training into planned phases", "Taking regular breaks during a match", "Scheduling games at specific time slots", "Rotating players through each position"],
                     correctAnswer: "Dividing training into planned phases",
                     explanation: "'Periodisation' is the systematic planning of athletic training into distinct cycles to optimise performance and recovery.",
                     explanationZh: "Periodisation是将运动训练系统地分为不同周期以优化表现和恢复的规划方法。"),

            Question(type: .fillInBlank, level: .C1, category: "sports",
                     prompt: "The sprinter tested positive for a banned substance and was accused of _____.",
                     options: [],
                     correctAnswer: "doping",
                     explanation: "'Doping' is the use of banned performance-enhancing drugs or methods in competitive sport.",
                     explanationZh: "Doping（兴奋剂）是在竞技体育中使用被禁止的提高成绩的药物或方法。"),

            Question(type: .wordToDefinition, level: .C1, category: "sports",
                     prompt: "What does 'plyometrics' refer to?",
                     options: ["Explosive jump-based training drills", "Slow stretching to improve flexibility", "Underwater resistance swimming exercises", "Weight-free balance and posture training"],
                     correctAnswer: "Explosive jump-based training drills",
                     explanation: "'Plyometrics' are exercises involving rapid stretching and contracting of muscles to increase speed and power.",
                     explanationZh: "Plyometrics（增强式训练）是通过肌肉快速拉伸和收缩来提高速度和力量的训练。"),

            Question(type: .multipleChoice, level: .C1, category: "sports",
                     prompt: "What does 'aggregate score' mean in a two-leg tie?",
                     options: ["The combined total from both matches", "The score at the end of extra time", "The goal difference across the full season", "The number of shots taken by both teams"],
                     correctAnswer: "The combined total from both matches",
                     explanation: "'Aggregate score' is the total of goals scored across both legs of a two-legged tie in knockout competitions.",
                     explanationZh: "Aggregate score是淘汰赛中两回合比赛进球总数的合计。"),

            Question(type: .multipleChoice, level: .C1, category: "sports",
                     prompt: "What does 'taper' mean in athletic training?",
                     options: ["To reduce training before a competition", "To increase intensity in the final week", "To switch sports during the off season", "To skip rest days to maximise gains now"],
                     correctAnswer: "To reduce training before a competition",
                     explanation: "'Taper' means to gradually reduce training volume and intensity before a major competition to allow full recovery.",
                     explanationZh: "Taper意思是在重大比赛前逐渐减少训练量和强度，以便充分恢复。"),
        ])

        // C2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C2, category: "sports",
                     prompt: "What does 'VO2 max' measure?",
                     options: ["Maximum oxygen uptake during exercise", "The highest heart rate ever recorded", "Total lung volume at full capacity now", "The peak speed reached in a sprint"],
                     correctAnswer: "Maximum oxygen uptake during exercise",
                     explanation: "'VO2 max' is the maximum rate of oxygen your body can use during intense exercise, a key indicator of cardiovascular fitness.",
                     explanationZh: "VO2 max是身体在高强度运动中能利用的最大氧气量，是心肺功能的关键指标。"),

            Question(type: .fillInBlank, level: .C2, category: "sports",
                     prompt: "The marathon runner hit the _____ at kilometre 32 and could barely continue.",
                     options: [],
                     correctAnswer: "wall",
                     explanation: "'Hit the wall' (or 'bonking') describes the sudden fatigue when glycogen stores are depleted during endurance exercise.",
                     explanationZh: "Hit the wall（撞墙）形容耐力运动中糖原耗尽时突然出现的极度疲劳。"),

            Question(type: .wordToDefinition, level: .C2, category: "sports",
                     prompt: "What does 'proprioception' mean?",
                     options: ["Awareness of your body's own position", "The ability to react quickly to stimuli", "Mental focus during intense competition", "Vision for tracking fast-moving objects"],
                     correctAnswer: "Awareness of your body's own position",
                     explanation: "'Proprioception' is the sense of your body's position and movement in space, crucial for balance and coordination.",
                     explanationZh: "Proprioception（本体感觉）是对身体在空间中的位置和运动的感知，对平衡和协调至关重要。"),

            Question(type: .multipleChoice, level: .C2, category: "sports",
                     prompt: "What does 'lactate threshold' refer to?",
                     options: ["The intensity where lactate accumulates", "The moment muscles completely give out", "The cooldown phase after intense work", "The first sign of muscle growth now"],
                     correctAnswer: "The intensity where lactate accumulates",
                     explanation: "'Lactate threshold' is the exercise intensity at which lactate begins to accumulate faster than it can be cleared from the blood.",
                     explanationZh: "Lactate threshold（乳酸阈值）是乳酸在血液中积累速度超过清除速度的运动强度。"),

            Question(type: .multipleChoice, level: .C2, category: "sports",
                     prompt: "What does 'biomechanics' study in sports science?",
                     options: ["Movement mechanics of the human body", "The psychology of team performance now", "Nutritional needs for peak performance", "Equipment design for safety standards now"],
                     correctAnswer: "Movement mechanics of the human body",
                     explanation: "'Biomechanics' is the study of how the body moves, applying principles of mechanics to human motion for performance improvement.",
                     explanationZh: "Biomechanics（生物力学）研究人体如何运动，将力学原理应用于人体运动以提高表现。"),
        ])

        // =====================================================
        // OUTDOORS
        // =====================================================

        // B1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B1, category: "outdoors",
                     prompt: "What does 'trail' mean in the outdoors?",
                     options: ["A path through the natural countryside", "A map showing all the local campsites", "A type of sturdy waterproof backpack", "A sign warning about dangerous wildlife"],
                     correctAnswer: "A path through the natural countryside",
                     explanation: "A 'trail' is a marked path or track through the countryside, forest, or mountains for walking or hiking.",
                     explanationZh: "Trail（小径）是乡间、森林或山区中标记好的步行或徒步路线。"),

            Question(type: .fillInBlank, level: .B1, category: "outdoors",
                     prompt: "Make sure to bring a water _____ so you don't get dehydrated on the hike.",
                     options: [],
                     correctAnswer: "bottle",
                     explanation: "A 'water bottle' is a container for carrying drinking water, essential for staying hydrated during outdoor activities.",
                     explanationZh: "Water bottle（水壶）是携带饮用水的容器，在户外活动中保持水分必不可少。"),

            Question(type: .wordToDefinition, level: .B1, category: "outdoors",
                     prompt: "What does 'campfire' mean?",
                     options: ["An open fire made at a campsite", "A portable stove for cooking meals", "A bright lantern hung on a tree", "A warm sleeping bag for the cold"],
                     correctAnswer: "An open fire made at a campsite",
                     explanation: "A 'campfire' is a fire made outdoors at a campsite, used for warmth, cooking, and socialising.",
                     explanationZh: "Campfire（营火）是在营地户外生的火，用于取暖、烹饪和社交。"),

            Question(type: .multipleChoice, level: .B1, category: "outdoors",
                     prompt: "What does 'binoculars' help you do?",
                     options: ["To see distant objects more clearly", "To find your direction using the stars", "To protect your eyes from the bright sun", "To hear sounds from far away clearly"],
                     correctAnswer: "To see distant objects more clearly",
                     explanation: "'Binoculars' are optical devices with two lenses that make distant objects appear closer and larger.",
                     explanationZh: "Binoculars（双筒望远镜）是有两个镜片的光学设备，使远处的物体看起来更近更大。"),

            Question(type: .multipleChoice, level: .B1, category: "outdoors",
                     prompt: "What does 'pitch a tent' mean?",
                     options: ["To set up a tent at a campsite", "To throw a ball across the open field", "To take a tent down and pack it up", "To buy a new tent from the shop"],
                     correctAnswer: "To set up a tent at a campsite",
                     explanation: "'Pitch a tent' means to set up and erect a tent at a camping location.",
                     explanationZh: "Pitch a tent意思是在露营地点搭建帐篷。"),
        ])

        // B2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .B2, category: "outdoors",
                     prompt: "What does 'terrain' mean?",
                     options: ["The physical features of an area", "The weather forecast for the full week", "The total distance of a hiking trail", "The wildlife living in a specific forest"],
                     correctAnswer: "The physical features of an area",
                     explanation: "'Terrain' refers to the natural features and characteristics of a stretch of land, such as hills, rocks, and valleys.",
                     explanationZh: "Terrain（地形）指一片土地的自然特征，如山丘、岩石和山谷。"),

            Question(type: .fillInBlank, level: .B2, category: "outdoors",
                     prompt: "We need to check the weather _____ before heading out on a long mountain hike.",
                     options: [],
                     correctAnswer: "forecast",
                     explanation: "A 'weather forecast' is a prediction of weather conditions for a particular area and time period.",
                     explanationZh: "Weather forecast（天气预报）是对某地区某时段天气状况的预测。"),

            Question(type: .wordToDefinition, level: .B2, category: "outdoors",
                     prompt: "What does 'orienteering' involve?",
                     options: ["Navigating cross-country with a map", "Rock climbing up a sheer cliff face", "Fishing in a fast-flowing river stream", "Camping without any modern equipment"],
                     correctAnswer: "Navigating cross-country with a map",
                     explanation: "'Orienteering' is a sport involving navigation across rough terrain using a map and compass to find checkpoints.",
                     explanationZh: "Orienteering（定向越野）是一项使用地图和指南针在复杂地形中导航寻找检查点的运动。"),

            Question(type: .multipleChoice, level: .B2, category: "outdoors",
                     prompt: "What is 'elevation gain' on a hike?",
                     options: ["The total height climbed going uphill", "The highest point reached on the trail", "The distance covered across flat ground", "The speed at which you climb uphill"],
                     correctAnswer: "The total height climbed going uphill",
                     explanation: "'Elevation gain' is the cumulative amount of uphill climbing over the course of a hike or route.",
                     explanationZh: "Elevation gain（累计爬升）是在一次徒步或路线中所有上坡攀登的累计高度。"),

            Question(type: .multipleChoice, level: .B2, category: "outdoors",
                     prompt: "What does 'forage' mean in an outdoor context?",
                     options: ["To search for wild food in nature", "To set up camp near a water source", "To follow animal tracks through the woods", "To build a shelter from fallen branches"],
                     correctAnswer: "To search for wild food in nature",
                     explanation: "'Forage' means to search for and collect wild food such as berries, mushrooms, and edible plants.",
                     explanationZh: "Forage意思是在野外寻找和采集野生食物，如浆果、蘑菇和可食用植物。"),
        ])

        // C1
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C1, category: "outdoors",
                     prompt: "What does 'scrambling' mean in hiking?",
                     options: ["Climbing steep rock using your hands", "Walking quickly on a flat gravel path", "Sliding carefully down a muddy hillside", "Wading through a shallow river crossing"],
                     correctAnswer: "Climbing steep rock using your hands",
                     explanation: "'Scrambling' is a method of ascending steep terrain that falls between hiking and rock climbing, requiring use of hands.",
                     explanationZh: "Scrambling是介于徒步和攀岩之间的攀登方式，需要用手攀爬陡峭地形。"),

            Question(type: .fillInBlank, level: .C1, category: "outdoors",
                     prompt: "The hikers used a _____ to safely cross the crevasse on the glacier.",
                     options: [],
                     correctAnswer: "rope",
                     explanation: "Ropes are essential safety equipment for glacier travel, used for roping team members together in case someone falls into a crevasse.",
                     explanationZh: "绳索是冰川旅行中必不可少的安全装备，用于将队员连接在一起，以防有人掉入冰裂缝。"),

            Question(type: .wordToDefinition, level: .C1, category: "outdoors",
                     prompt: "What does 'bushcraft' refer to?",
                     options: ["Wilderness survival skills and knowledge", "The study of different plant species now", "Commercial guided adventure tour packages", "Competitive trail running in the forest"],
                     correctAnswer: "Wilderness survival skills and knowledge",
                     explanation: "'Bushcraft' encompasses skills for thriving in the natural environment: fire-making, shelter-building, foraging, and navigation.",
                     explanationZh: "Bushcraft包括在自然环境中生存的技能：生火、搭建庇护所、觅食和导航。"),

            Question(type: .multipleChoice, level: .C1, category: "outdoors",
                     prompt: "What does 'cairn' refer to on a hiking trail?",
                     options: ["A stack of stones marking the route", "A wooden sign showing the trail name", "A rest area with benches and shade", "A stream crossing with stepping stones"],
                     correctAnswer: "A stack of stones marking the route",
                     explanation: "A 'cairn' is a human-made pile of stones used as a trail marker, especially in areas without clear paths.",
                     explanationZh: "Cairn（石堆路标）是人工堆砌的石头，用作路线标记，特别是在没有明显路径的地区。"),

            Question(type: .multipleChoice, level: .C1, category: "outdoors",
                     prompt: "What does 'Leave No Trace' mean as a principle?",
                     options: ["To minimise your impact on nature", "To avoid leaving footprints in the mud", "To pack only lightweight gear for trips", "To hike in a group for better safety"],
                     correctAnswer: "To minimise your impact on nature",
                     explanation: "'Leave No Trace' is a set of outdoor ethics promoting conservation by minimising human impact on natural environments.",
                     explanationZh: "Leave No Trace（不留痕迹）是一套户外伦理准则，倡导通过减少人类对自然环境的影响来保护自然。"),
        ])

        // C2
        q.append(contentsOf: [
            Question(type: .multipleChoice, level: .C2, category: "outdoors",
                     prompt: "What does 'alpinism' specifically refer to?",
                     options: ["Climbing high mountain peaks on routes", "Skiing down groomed resort slope runs", "Hiking gentle rolling hills in summer", "Kayaking through white-water river rapids"],
                     correctAnswer: "Climbing high mountain peaks on routes",
                     explanation: "'Alpinism' is the sport of climbing high mountains, particularly involving technical routes on rock, ice, and mixed terrain.",
                     explanationZh: "Alpinism（登山运动）是攀登高山的运动，特别涉及岩石、冰和混合地形上的技术路线。"),

            Question(type: .fillInBlank, level: .C2, category: "outdoors",
                     prompt: "At high altitude, climbers risk developing _____ oedema if they ascend too quickly.",
                     options: [],
                     correctAnswer: "pulmonary",
                     explanation: "'Pulmonary oedema' (HAPE) is a life-threatening condition where fluid accumulates in the lungs due to rapid altitude gain.",
                     explanationZh: "Pulmonary oedema（肺水肿，即HAPE）是由于海拔快速上升导致肺部积液的危及生命的病症。"),

            Question(type: .wordToDefinition, level: .C2, category: "outdoors",
                     prompt: "What does 'acclimatisation' mean in mountaineering?",
                     options: ["Gradually adapting to higher altitude", "Training on flat ground before a climb", "Learning technical rope handling skills", "Studying weather patterns for the route"],
                     correctAnswer: "Gradually adapting to higher altitude",
                     explanation: "'Acclimatisation' is the physiological process of gradually adjusting to decreased oxygen at higher elevations.",
                     explanationZh: "Acclimatisation（适应高海拔）是身体逐渐适应高海拔低氧环境的生理过程。"),

            Question(type: .multipleChoice, level: .C2, category: "outdoors",
                     prompt: "What is a 'cornice' in mountaineering?",
                     options: ["An overhanging ledge of wind-blown snow", "A deep crack running through the glacier", "A steep narrow ridge between two peaks", "A frozen waterfall popular for ice climbing"],
                     correctAnswer: "An overhanging ledge of wind-blown snow",
                     explanation: "A 'cornice' is an overhanging mass of hardened snow at the edge of a ridge, formed by wind and extremely dangerous.",
                     explanationZh: "Cornice（雪檐）是山脊边缘由风吹积形成的悬垂硬雪块，非常危险。"),

            Question(type: .multipleChoice, level: .C2, category: "outdoors",
                     prompt: "What does 'whiteout' mean in outdoor conditions?",
                     options: ["Blizzard conditions with zero visibility", "A clear sky reflecting off fresh snow now", "Fog that settles only in low valley areas", "Bright sunlight causing temporary snow blindness"],
                     correctAnswer: "Blizzard conditions with zero visibility",
                     explanation: "A 'whiteout' is severe weather where snow and cloud merge, making it impossible to distinguish ground from sky.",
                     explanationZh: "Whiteout（白化天气）是雪和云融为一体的恶劣天气，使人无法分辨地面和天空。"),
        ])

        return q
    }()
}
