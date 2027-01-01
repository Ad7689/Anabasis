extends RefCounted
## Every story the road can tell: who you were, whom you meet and how it ends.
## journey.gd reads these tables and knows nothing about any single entry.
##
## Words in braces are filled in by Journey.say(): {you} {origin} {kin} {teacher}
## {shadow} {target} {loved} {spared} {grudge} {foe} {weapon}.
##
## An answer's "gives", and "does", "won" and "fail" on an option, may hold:
##   body: {rating: change}, skill, grapple, coins, armor, shield, weapon: [kind, make],
##   heirloom (a finer weapon), origin (raises what your origin gave you),
##   nerve, mark (harden or open afterwards), mend (the worst wound), clue, late (days lost), fact: name, fate: {role: word}, save: role (someone new)
##   after: what the player reads, tells: the line it adds to the written life.
## An option may also cost coins ("price"), be a chance ("odds", with "by" the rating
## that moves it) or start a fight ("fight": "foe" or a role from the cast).
## "armed" and "hurt" hide an option from someone without a weapon or a bad wound.
## "open" and "hard" show an option only to someone the road has changed that way.
## A foe may have a "kind" from others.gd, or "any". "dark": true is a fight without light.
## "when" lists facts an event needs, "!" in front means without.

const D = preload("res://scripts/data.gd")

const QUESTIONS := ["Where are you from?", "Who taught you to fight?", "What went wrong?", "What do you want?"]

const ORIGINS := {
	"mine": {"title": "A salt mine", "text": "You hauled before you could read.", "frame": "Powerful", "kin": "miners", "life": "of the salt mines",
		"gives": {"body": {D.STRENGTH: 8, D.CARDIO: -6}}},
	"ferry": {"title": "A river ferry", "text": "Rope, oars, and strangers who would not pay.", "frame": "Compact", "kin": "ferry folk", "life": "of the river",
		"gives": {"body": {D.GRIP: 8}, "coins": 6}},
	"house": {"title": "A house with servants", "text": "You were one of the servants.", "frame": "Wiry", "kin": "servants", "life": "who was born in service",
		"gives": {"body": {D.COORDINATION: 6}, "coins": 24}},
	"hills": {"title": "The high pastures", "text": "Goats, weather, and nobody to talk to.", "frame": "Average", "kin": "herders", "life": "of the high pastures",
		"gives": {"body": {D.CARDIO: 10, D.MUSCULAR: 6}}},
	"yard": {"title": "A butcher’s yard", "text": "You know where everything is attached.", "frame": "Powerful", "kin": "butchers", "life": "of the butchers’ yard",
		"gives": {"body": {D.PAIN_TOLERANCE: 6}, "skill": 6}},
	"show": {"title": "A traveling show", "text": "You fell off things for money.", "frame": "Wiry", "kin": "show people", "life": "who grew up in a traveling show",
		"gives": {"body": {D.FLEXIBILITY: 12, D.REFLEXES: 4}}},
	"order": {"title": "A house of prayer", "text": "Silence, cold water, and the cane.", "frame": "Average", "kin": "pilgrims", "life": "who was raised by an order",
		"gives": {"body": {D.PAIN_TOLERANCE: 14}}},
	"camp": {"title": "An army camp", "text": "Your cradle was a supply wagon.", "frame": "Compact", "kin": "camp followers", "life": "who was born behind an army",
		"gives": {"body": {D.MUSCULAR: 4}, "grapple": 8, "coins": 8}},
}

const TEACHERS := {
	"deserter": {"title": "A deserter", "text": "They drilled you behind a barn and never used their real name.", "call": "the deserter", "weapon": "spear", "hunters": "soldiers",
		"gives": {"skill": 26, "grapple": 5}, "life": "A deserter taught them the spear."},
	"mother": {"title": "Your mother", "text": "With the sabre she was supposed to have sold.", "call": "your mother", "weapon": "sabre", "hunters": "debt collectors",
		"gives": {"skill": 24, "body": {D.COORDINATION: 4}}, "life": "Their mother taught them the sabre."},
	"nobody": {"title": "Nobody", "text": "You lost until you stopped losing.", "call": "the one who beat you most", "weapon": "", "hunters": "old enemies",
		"gives": {"skill": 34, "grapple": 28, "body": {D.PAIN_TOLERANCE: 8, D.REFLEXES: 6}}, "life": "Nobody taught them to fight."},
	"cutter": {"title": "A woodcutter", "text": "Trees first. Then the people who stole them.", "call": "the woodcutter", "weapon": "hatchet", "hunters": "foresters",
		"gives": {"skill": 24, "body": {D.STRENGTH: 4}}, "life": "A woodcutter taught them the hatchet."},
	"duelist": {"title": "A ruined duelist", "text": "Half the lessons were about wine.", "call": "the duelist", "weapon": "sabre", "hunters": "angry cousins",
		"gives": {"skill": 30, "coins": -6}, "life": "A ruined duelist taught them the sabre."},
	"thief": {"title": "A thief", "text": "“Close enough to smell them,” they said, every time.", "call": "the thief", "weapon": "dagger", "hunters": "watchmen",
		"gives": {"skill": 26, "body": {D.REFLEXES: 4}}, "life": "A thief taught them the dagger."},
	"smith": {"title": "A smith", "text": "You learned what a hammer does to iron, and then to helmets.", "call": "the smith", "weapon": "mace", "hunters": "guild men",
		"gives": {"skill": 24, "body": {D.GRIP: 4}}, "life": "A smith taught them the mace."},
	"wrestler": {"title": "A fairground wrestler", "text": "They threw you forty times a day for a year.", "call": "the wrestler", "weapon": "", "hunters": "bookmakers",
		"gives": {"skill": 22, "grapple": 46, "body": {D.GRIP: 6, D.FLEXIBILITY: 4}}, "life": "A fairground wrestler taught them to throw people."},
}

## Each leaves someone behind, the shadow. meet, right, and sore are used when they turn up.
const WRONGS := {
	"ran": {"title": "You ran from a collapse", "text": "{shadow} was behind you, calling.", "call": "the one you left", "weapon": "hatchet",
		"gives": {"body": {D.REFLEXES: 8}}, "life": "They ran from a collapse and left {shadow} under it.",
		"meet": "{shadow} walks with two sticks now. They know your face before you know theirs. “I could hear you running,” they say.",
		"right": "Stay and carry their load to the next town", "sore": "{shadow} has thrown the sticks away and stands in the road."},
	"killed": {"title": "You killed a friend", "text": "It was a stupid fight over a stupid thing.", "call": "your friend’s kin", "weapon": "sabre",
		"gives": {"skill": 8}, "life": "They killed a friend over nothing.",
		"meet": "{shadow} has the same eyes as the friend you killed. They put a cup down in front of you and ask what the last words were.",
		"right": "Tell them the truth, all of it", "sore": "{shadow} has been drinking, and has brought a blade."},
	"sold": {"title": "You were sold", "text": "{shadow} got nine silver for you.", "call": "the one who sold you", "weapon": "dagger",
		"gives": {"body": {D.PAIN_TOLERANCE: 8}, "grapple": 6}, "life": "{shadow} sold them for nine silver.",
		"meet": "{shadow} is thinner than you remember, selling buttons from a tray. They count out nine silver and hold it up to you.",
		"right": "Take nothing and sit with them a while", "sore": "{shadow} has decided it is safer if you are dead."},
	"blame": {"title": "You took the blame", "text": "Two years in a cell for what {shadow} did.", "call": "the guilty one", "weapon": "mace",
		"gives": {"body": {D.STRENGTH: 6}, "grapple": 8}, "life": "They spent two years in a cell for what {shadow} did.",
		"meet": "{shadow} has a good coat and a shop with their name over it. They see you through the window and do not run.",
		"right": "Tell them it is finished", "sore": "{shadow} has hired nobody. They have come to do it themselves."},
	"cards": {"title": "You lost at cards", "text": "You wagered something that was not yours.", "call": "your creditor", "weapon": "dagger",
		"gives": {"body": {D.COORDINATION: 4}, "coins": 18}, "life": "They gambled away something that was not theirs, and {shadow} holds the debt.",
		"meet": "{shadow} sits down across from you and lays out a deck, face up. “You still owe me,” they say, quite kindly.",
		"right": "Work it off for a few days", "sore": "{shadow} no longer wants the money."},
	"burned": {"title": "You burned a house down", "text": "You were sure it was empty.", "call": "the one from the house", "weapon": "spear",
		"gives": {"body": {D.PAIN_TOLERANCE: 10}}, "life": "They burned down a house that was not empty.",
		"meet": "{shadow} keeps one side of their face turned away. They ask if you are warm enough by the fire.",
		"right": "Help them raise the new roof", "sore": "{shadow} has a torch in one hand."},
	"robbed": {"title": "Your partner robbed you", "text": "{shadow} took everything but the clothes.", "call": "your old partner", "weapon": "sabre",
		"gives": {"body": {D.REFLEXES: 5, D.COORDINATION: 4}, "coins": -8}, "life": "{shadow}, their partner, robbed them and ran.",
		"meet": "{shadow} laughs when they see you, as if nothing had happened, and then sees that something did.",
		"right": "Hear them out", "sore": "{shadow} wants to be sure you never catch up again."},
	"oath": {"title": "You broke an oath", "text": "You swore to {shadow} that you would hold the gate.", "call": "the one you swore to", "weapon": "spear",
		"gives": {"body": {D.CARDIO: 8}}, "life": "They swore to hold a gate, and did not.",
		"meet": "{shadow} still wears the gatekeeper’s ring. “Nine people,” they say. “I wrote down the names, if you want them.”",
		"right": "Take the list and read it aloud", "sore": "{shadow} has come to hold you to your word."},
}

## reasons fill {reason}. Each motive has its own last stop and two ways to close.
const MOTIVES := {
	"revenge": {"title": "Revenge", "text": "{target} is still alive, and lives well.", "call": "the one you hunt", "gives": {"body": {D.STRENGTH: 4}},
		"reasons": ["hanged their father from his own door", "drowned their village to win a wager", "cut out a friend’s tongue for singing"],
		"life": "{target} {reason}, and they went looking.", "place": "The house of {target}",
		"scene": "{target} is at supper. Nobody at the table looks surprised. “I wondered which one you would be,” they say, and reach for their weapon.",
		"stealth": "Come in through the kitchen, before {target} can arm",
		"close": [["Finish it", "{target} did not get up again. {you} sat down in the empty chair and ate what was left."],
			["Leave them alive, and alone", "{you} left {target} alive in an empty house, which was worse."]]},
	"save": {"title": "Bring someone home", "text": "{target} has {loved}.", "call": "the one who took them", "gives": {"body": {D.CARDIO: 4}},
		"reasons": ["took {loved} as payment", "took {loved} and would not say why", "bought {loved} from someone who had no right to sell"],
		"life": "{target} {reason}, and they went to fetch them back.", "place": "Where {loved} is kept",
		"scene": "{loved} is behind a door you can hear breathing through. {target} is in front of it. “You could have sent money,” they say.",
		"stealth": "Get word to {loved} first, so {target} finds the armor gone",
		"close": [["Take {loved} home", "{you} and {loved} walked home slowly, and did not talk about it until the river."],
			["Ask {loved} where they want to go", "{loved} did not want to go home. {you} walked with them anyway, as far as the sea."]]},
	"best": {"title": "To be the best", "text": "Nobody has ever beaten {target}.", "call": "the one nobody has beaten", "gives": {"skill": 5},
		"reasons": ["had never lost", "had stopped counting the people they beat", "was said to fight with their eyes closed"],
		"life": "{target} {reason}, and they could not leave that alone.", "place": "The yard of {target}",
		"scene": "{target} is sweeping the yard. There is a row of other people’s weapons along the wall, and a gap in it. They lean the broom there and turn around.",
		"stealth": "Refuse the fight unless {target} takes off the armor",
		"close": [["Hang their weapon on the wall", "{you} swept the yard, hung up the weapon and waited for the next one to come."],
			["Walk away from the yard", "{you} left the gate open behind them and never said whose yard it had been."]]},
	"truth": {"title": "The truth", "text": "{target} keeps a door.", "call": "the one who keeps the door", "gives": {"body": {D.PAIN_TOLERANCE: 4}, "fact": "seeker"},
		"reasons": ["had kept the same door since before the hills were named", "had been asked what was behind the door, and had laughed until it was dark", "had let one person through, who came back and would only draw circles"],
		"life": "{target} {reason}, and they had to know.", "place": "The door {target} keeps",
		"scene": "A door, standing in a field, with nothing holding it up. {target} has been sitting against it. When they stand, they keep standing for longer than a person would. “Nobody has ever wanted in,” they say. “They only want to know.”",
		"stealth": "Tell {target} what you have learned, and ask for the armor back",
		"close": [["Open the door", "{you} opened the door, looked for about as long as it takes to read this, and closed it. They were kind to everyone after that, and would not say why."],
			["Lock it and sit down", "{you} sat down with their back against the door. It was warm. Somebody has to."]]},
}
## The last choice of someone who has hardened until there was nothing left to want.
const FORGOTTEN := [["Try to remember why you came", "{you} stood over {target} for a long time, trying to remember what it had been for."],
	["Look for the next one", "{you} stepped over {target} and kept walking. There was no reason to. There had not been one for a while."]]

## What a fright can make of someone. The numbers live in journey.gd.
const MARKS := {
	"hard": {"title": "Let it close over", "text": "It happened to somebody. It need not have been you.", "after": "You put it where you put the others. It goes in easily.", "tells": "{you} did not speak of it, and after a while did not think of it."},
	"open": {"title": "Keep looking at it", "text": "There was something in it that you nearly understood.", "after": "You go over it until morning. By then you can hear the grass.", "tells": "{you} kept looking at it, and began to hear things."},
}

const EVENTS := {
	# ── Fights ──
	"toll": {"kind": "fight", "title": "A toll bridge", "hint": "Someone is charging for it.", "foe": {"title": "The Toll Collector"},
		"text": "Two planks over brown water. {foe} sits in the middle with their feet hanging down. “Fifteen silver,” they say. “Or whatever that is you’re carrying.”",
		"options": [
			{"label": "Fight for the bridge", "fight": "foe", "won": {"coins": 18, "after": "The toll box was under the planks the whole time.", "tells": "{you} beat {foe} on a toll bridge and took the box."}},
			{"label": "Pay", "price": 15, "does": {"after": "{foe} bites each coin and lifts their feet to let you past."}},
			{"label": "Jump for the far bank", "odds": 30, "by": D.COORDINATION, "does": {"body": {D.COORDINATION: 3}, "after": "You land on your hands in the mud. Behind you, {foe} starts to laugh, and then claps."},
				"fail": {"fight": "foe", "after": "You come up short, and {foe} is waiting when you climb out.", "won": {"coins": 10, "tells": "{you} fell off a bridge, climbed out and beat the one who had laughed."}}}]},
	"levy": {"kind": "fight", "title": "An army camp", "hint": "They are short of people.", "foe": {"title": "The Sergeant"},
		"text": "A sergeant is counting heads, and yours makes one more. “Nobody walks past,” says {foe}. “You can beat me, or you can carry water.”",
		"options": [
			{"label": "Beat the sergeant", "fight": "foe", "won": {"skill": 3, "coins": 10, "after": "The soldiers make a lane for you to leave by. Some of them salute.", "tells": "{you} fought a sergeant for the right to walk past an army."}},
			{"label": "Drill with them for two days", "does": {"skill": 8, "late": 2, "after": "You carry water, and you learn why they stand the way they stand.", "tells": "{you} drilled with an army for two days and left before the war."}}]},
	"wedding": {"kind": "fight", "title": "A wedding", "hint": "Music, and somebody shouting.", "foe": {"weapon": "", "title": "The Best Man"},
		"text": "You only wanted water. {foe}, in a good shirt, wants to know who you are to be looking at anyone, and has already put up their fists.",
		"options": [
			{"label": "Put them on the floor", "fight": "foe", "won": {"grapple": 6, "coins": 8, "after": "The bride’s grandmother sends you off with a pie and a handful of silver.", "tells": "{you} beat the best man at a stranger’s wedding and was given a pie."}},
			{"label": "Drink their health and go", "does": {"nerve": 12, "after": "{foe} hugs you. It hurts a little."}}]},
	"fair": {"kind": "fight", "title": "A market ring", "hint": "A rope, a crowd and a purse.", "foe": {},
		"text": "The rope is tied to four carts. {foe} has beaten three farmhands since noon and is hardly sweating. The purse is thirty silver.",
		"options": [
			{"label": "Step over the rope", "fight": "foe", "won": {"coins": 30, "after": "They pay you in small coins, and a boy asks if he can carry your weapon.", "tells": "{you} won a purse in a market ring."}},
			{"label": "Bet on the next farmhand", "price": 10, "odds": 45, "by": D.REFLEXES, "does": {"coins": 30, "after": "You saw the limp nobody else had seen. {foe} goes down in the second minute."}, "fail": {"after": "The farmhand lasts four blows."}}]},
	"farm": {"kind": "fight", "title": "A burned farm", "hint": "Smoke, and one person moving.", "foe": {"title": "The Looter"},
		"text": "The roof is down. {foe} is pulling a mail shirt out of a chest that is plainly not theirs. Somebody is crying in the well.",
		"options": [
			{"label": "Drive them off", "fight": "foe", "won": {"armor": 1, "after": "The farmer climbs out of the well and makes you take the mail shirt. There is nobody left it would fit.", "tells": "{you} drove {foe} off a burned farm, and was given a dead man’s mail."}},
			{"label": "Split what is left", "does": {"coins": 32, "fact": "looted", "after": "You take the spoons. The crying in the well stops while you count them.", "tells": "{you} robbed a burned farm while someone listened from the well."}}]},
	"ambush": {"kind": "fight", "title": "A narrow road", "hint": "The birds have stopped.", "foe": {"title": "The Cutpurse"},
		"text": "High banks on both sides. You have heard the same footstep behind you three times now. When you stop, so does {foe}.",
		"options": [
			{"label": "Turn around", "fight": "foe", "won": {"coins": 16, "body": {D.REFLEXES: 3}, "after": "They had other people’s rings on a string. You leave the string on a branch.", "tells": "{you} turned on a footstep in a narrow road."}},
			{"label": "Run for the open", "odds": 35, "by": D.CARDIO, "does": {"body": {D.CARDIO: 4}, "after": "You run until the banks fall away, and then some more."},
				"fail": {"fight": "foe", "after": "{foe} is faster, and you are out of breath.", "won": {"coins": 12, "tells": "{you} ran, was caught and won anyway."}}}]},
	"cart": {"kind": "fight", "title": "Night work", "hint": "A covered cart needs a guard.", "foe": {},
		"text": "The driver will not say what is under the cloth. Thirty silver to walk beside it until dawn. Around midnight, {foe} steps out from behind a wall and says it belongs to them.",
		"options": [
			{"label": "Guard the cart", "fight": "foe", "won": {"coins": 30, "after": "At dawn you look under the cloth. It is a piano.", "tells": "{you} fought {foe} in the dark over a piano."}},
			{"label": "Let them have it", "does": {"coins": 12, "clue": 1, "after": "{foe} is surprised, and grateful, and knows something about {target}.", "tells": "{you} gave up a cart and learned something about {target}."}}]},
	"name": {"kind": "fight", "title": "Someone who knows your name", "hint": "They have been asking for you.", "foe": {},
		"text": "{foe} has walked two days to meet whoever it was that won. They are polite about it. They have brought a friend to hold their coat.",
		"options": [
			{"label": "Give them what they came for", "fight": "foe", "won": {"skill": 6, "after": "The friend hands the coat to you by mistake.", "tells": "{you} was challenged by name for the first time, and won."}},
			{"label": "Say you are someone else", "does": {"body": {D.PAIN_TOLERANCE: 2}, "after": "{foe} looks at your hands for a while, and then goes home."}}], "when": ["won"]},
	"servant": {"kind": "fight", "title": "The colors of {target}", "hint": "One of theirs, alone.", "foe": {},
		"text": "{foe} wears a badge you have been looking for. They are alone, eating an apple, and have not noticed you noticing.",
		"options": [
			{"label": "Take them now", "fight": "foe", "won": {"clue": 1, "coins": 10, "after": "{foe} tells you which door {target} never locks.", "tells": "{you} beat one of {target}’s own, and learned which door is never locked."}},
			{"label": "Buy them another apple, and talk", "price": 22, "does": {"clue": 1, "after": "It turns out nobody has ever asked {foe} a question before.", "tells": "{you} bought a servant of {target} an apple, and listened."}}]},
	"grudge": {"kind": "fight", "title": "{grudge}, again", "hint": "You have met before.", "foe": {"role": "grudge"}, "when": ["grudge"],
		"text": "{grudge} has healed crooked and practiced since. “I go over it every night,” they say. “This time I step left.”",
		"options": [
			{"label": "See if they do", "fight": "grudge", "won": {"skill": 4, "coins": 10, "after": "They did step left.", "tells": "{grudge} came back for another try, and {you} beat them twice."}},
			{"label": "Say they were the better one", "does": {"fate": {"grudge": "gone"}, "after": "{grudge} waits for the joke. When there isn’t one, they sit down in the road."}}]},
	"hunters": {"kind": "fight", "title": "People looking for {teacher}", "hint": "They have a drawing.", "foe": {}, "when": ["teacher", "!sold"],
		"text": "The drawing is bad, but it is {teacher}. {foe} speaks for the rest. “Forty silver for where. Nothing at all for lying.”",
		"options": [
			{"label": "Answer with your {weapon}", "fight": "foe", "won": {"fact": "loyal", "skill": 3, "coins": 8, "after": "You burn the drawing. It was a bad drawing.", "tells": "{you} fought {foe} rather than give up {teacher}."}},
			{"label": "Lie", "odds": 50, "does": {"fact": "loyal", "after": "You send them north with great confidence."}, "fail": {"fight": "foe", "after": "“That’s a river,” says {foe}.", "won": {"fact": "loyal", "tells": "{you} lied badly to protect {teacher}, and then fought well."}}},
			{"label": "Tell them", "does": {"coins": 40, "fact": "sold", "after": "They pay without counting. You count it, later.", "tells": "{you} sold {teacher} for forty silver."}}]},
	"betrayed": {"kind": "fight", "title": "{teacher}", "hint": "They got away.", "foe": {"role": "teacher"}, "when": ["sold", "teacher"],
		"text": "{teacher} has new scars on both wrists. They look at how you are standing. “I taught you that,” they say, and set their feet the same way.",
		"options": [
			{"label": "Fight your teacher", "fight": "teacher", "won": {"skill": 8, "nerve": -15, "after": "At the end they corrected your grip.", "tells": "{you} sold {teacher}, and then had to fight them."}},
			{"label": "Give back the forty silver", "price": 40, "does": {"fact": "forgiven", "fate": {"teacher": "gone"}, "after": "{teacher} throws it in the river and walks the other way.", "tells": "{you} tried to give the silver back. {teacher} threw it in the river."}}]},
	"sore": {"kind": "fight", "title": "{shadow}, waiting", "hint": "You walked away once already.", "foe": {"role": "shadow"}, "when": ["walked", "shadow"],
		"text": "{sore}",
		"options": [
			{"label": "Fight", "fight": "shadow", "won": {"body": {D.PAIN_TOLERANCE: 5}, "after": "It does not feel like winning.", "tells": "{you} walked away from {shadow} once, and the second time could not."}},
			{"label": "Kneel and wait", "odds": 60, "does": {"fate": {"shadow": "gone"}, "body": {D.PAIN_TOLERANCE: 8}, "after": "You hear them breathing above you. Then you hear them walk away.", "tells": "{you} knelt in front of {shadow}, and was allowed to get up."},
				"fail": {"fight": "shadow", "after": "{shadow} does not accept it.", "won": {"tells": "{you} knelt in front of {shadow}, and had to get up fighting."}}}]},
	"owners": {"kind": "fight", "title": "Familiar spoons", "hint": "Someone recognizes your bag.", "foe": {"title": "The Farmer’s Child"}, "when": ["looted"],
		"text": "{foe} was in the well. They heard every word. They have borrowed a weapon and do not hold it badly.",
		"options": [
			{"label": "Defend yourself", "fight": "foe", "won": {"after": "You leave the spoons beside them.", "tells": "The one from the well found {you}, and lost."}},
			{"label": "Give everything back", "price": 32, "does": {"body": {D.PAIN_TOLERANCE: 3}, "after": "They count the spoons twice. One is missing, and you both know it.", "tells": "{you} gave the spoons back."}}]},
	# ── People ──
	"kin": {"kind": "people", "title": "A camp of {kin}", "hint": "They talk the way you used to.",
		"text": "They know you by your vowels. There is soup. One of them asks whether you are ever coming back, and everybody finds something to do with their hands.",
		"options": [
			{"label": "Work beside them for a day", "does": {"origin": 7, "late": 1, "after": "Your body remembers all of it.", "tells": "{you} worked a day among {kin}, and slept without dreaming."}},
			{"label": "Ask about {target}", "does": {"clue": 1, "after": "Somebody’s cousin once mended a roof there.", "tells": "A cousin among the {kin} knew {target}’s house."}},
			{"label": "Take what they offer and go", "does": {"coins": 18, "nerve": 12, "after": "They had collected it before you sat down."}}]},
	"teacher": {"kind": "people", "title": "{teacher}", "hint": "You would know that walk anywhere.", "when": ["teacher", "!sold"],
		"text": "{teacher} is older than you had decided they were. They watch you put your things down. “Show me,” they say.",
		"options": [
			{"label": "Practice until dark", "does": {"skill": 8, "late": 1, "nerve": 10, "after": "They only stop you twice. Last time it was every breath.", "tells": "{you} found {teacher} on the road and practiced until dark."}},
			{"label": "Fight them in earnest", "fight": "teacher", "won": {"skill": 15, "after": "{teacher} spits out a tooth and looks delighted.", "fate": {"teacher": "alive"}, "tells": "{you} finally beat {teacher}, who was delighted."}},
			{"label": "Ask for their weapon", "does": {"heirloom": 1, "after": "“I was going to be buried with it,” they say, and hand it over.", "tells": "{teacher} gave {you} the weapon they had meant to be buried with."}, "armed": true}]},
	"shadow": {"kind": "people", "title": "{shadow}", "hint": "You had hoped not to.", "when": ["shadow", "!walked", "!settled"],
		"text": "{meet}",
		"options": [
			{"label": "{right}", "does": {"body": {D.PAIN_TOLERANCE: 7}, "late": 1, "fact": "settled", "after": "It is not forgiveness. But they hold the door for you.", "tells": "{you} made what peace could be made with {shadow}."}},
			{"label": "Settle it with weapons", "fight": "shadow", "won": {"fact": "settled", "skill": 4, "after": "Now it is finished, and it is still there.", "tells": "{you} met {shadow} again, and settled it with weapons."}},
			{"label": "Walk away", "does": {"fact": "walked", "after": "You can feel them watching until the road bends."}}]},
	"repaid": {"kind": "people", "title": "{spared}", "hint": "You let them live.", "when": ["spared"],
		"text": "{spared} gets up so fast that their chair falls over. Then they laugh, and pull out the one next to them.",
		"options": [
			{"label": "Ask how they nearly had you", "does": {"skill": 9, "fate": {"spared": "gone"}, "after": "They show you, slowly, with a spoon.", "tells": "{spared}, whom {you} had spared, taught them the blow that nearly killed them."}},
			{"label": "Ask about {target}", "does": {"clue": 1, "fate": {"spared": "gone"}, "after": "They know a great deal, and lower their voice.", "tells": "{spared}, once spared, told {you} about {target}."}},
			{"label": "Let them pay for supper", "does": {"coins": 24, "fate": {"spared": "gone"}, "after": "They pay for supper, and for a good deal more."}}]},
	"bones": {"kind": "people", "title": "A bonesetter", "hint": "Smells of camphor.",
		"text": "Jars, a skeleton with its hat on, and a table with straps. “I don’t only mend,” the bonesetter says. “I improve.”",
		"options": [
			{"label": "Have your joints opened", "price": 10, "does": {"body": {D.FLEXIBILITY: 10}, "after": "You hear it more than you feel it."}},
			{"label": "Have your hands hardened", "price": 10, "does": {"body": {D.GRIP: 8}, "after": "Hot sand, cold water, hot sand."}},
			{"label": "Have your worst wound set", "price": 12, "hurt": true, "does": {"mend": 1, "after": "“This is the part people shout at,” says the bonesetter, and is right."}},
			{"label": "Learn where it hurts most", "price": 16, "does": {"skill": 6, "after": "The skeleton is very patient about it."}}]},
	"pit": {"kind": "people", "title": "A wrestling pit", "hint": "Somebody lands, and somebody cheers.",
		"text": "It is a hole with sand in it. They take anyone. The smallest of them is throwing the largest, over and over, to make a point.",
		"options": [
			{"label": "Get in", "does": {"grapple": 10, "late": 1, "after": "You learn eleven ways to land.", "tells": "{you} spent a day being thrown into sand, and learned to throw."}},
			{"label": "Lift stones with the big one", "does": {"body": {D.STRENGTH: 6}, "late": 1, "after": "They hum while they do it. By evening, so do you."}},
			{"label": "Watch and keep walking", "does": {"grapple": 4, "after": "Hips, you think. It is all in the hips."}}]},
	"peddler": {"kind": "people", "title": "A peddler", "hint": "A mule with too much on it.",
		"text": "“Everything here belonged to someone braver than me,” the peddler says, and starts unrolling cloth.",
		"options": [
			{"label": "Buy a better {weapon}", "price": 20, "does": {"heirloom": 1, "after": "There is a name scratched into it. You decide not to read it."}, "armed": true},
			{"label": "Buy a round shield", "price": 12, "does": {"shield": 1, "after": "One dent, exactly where a face would be."}},
			{"label": "Play cards for the night", "price": 8, "odds": 40, "by": D.COORDINATION, "does": {"coins": 28, "after": "The mule gives you a look."}, "fail": {"after": "You are fairly sure about the sleeve, but not sure enough."}}]},
	"child": {"kind": "people", "title": "A child, following", "hint": "They think you have not seen.", "when": ["!child"],
		"text": "They have been behind you since morning, jumping from shadow to shadow. Up close they are about seven and very angry about it.",
		"options": [
			{"label": "Take them home", "does": {"late": 1, "fact": "child", "body": {D.MUSCULAR: 4}, "after": "You carry them the last hour. They deny having slept.", "tells": "{you} carried a lost child home."}},
			{"label": "Give them silver and point the way", "price": 8, "does": {"fact": "child", "after": "They bite the coin. You wonder who taught them that."}},
			{"label": "Walk faster", "does": {"body": {D.CARDIO: 3}, "after": "After a while there is only your own footstep."}}]},
	"parent": {"kind": "people", "title": "An armorer’s yard", "hint": "A small, angry face at the window.", "when": ["child", "!thanked"],
		"text": "“THAT one,” says the child from the road, pointing. The armorer puts down the hammer, wipes both hands and takes yours.",
		"options": [
			{"label": "Accept a mail shirt", "does": {"armor": 1, "fact": "thanked", "after": "It has been let out at the shoulders. They had measured you while you were talking.", "tells": "The child’s parent was an armorer, and did not forget."}},
			{"label": "Accept a better weapon", "does": {"heirloom": 1, "fact": "thanked", "after": "The child has scratched a goat into the handle.", "tells": "The child’s parent was an armorer. There was a goat scratched into the handle."}, "armed": true},
			{"label": "Accept the silver", "does": {"coins": 40, "fact": "thanked", "after": "The child counts it out to you, one at a time."}}]},
	"tree": {"kind": "people", "title": "A hanging tree", "hint": "The rope is still moving.",
		"text": "Whoever did it has only just left. The one on the rope has got two fingers under it and is looking straight at you.",
		"options": [
			{"label": "Cut them down", "does": {"save": "spared", "nerve": 8, "after": "They cannot speak yet. They hold on to your sleeve for a while, and then go.", "tells": "{you} cut {spared} down from a hanging tree."}},
			{"label": "Hold them up and ask questions", "does": {"clue": 1, "save": "grudge", "after": "They tell you about {target}, and a few other things, about you.", "tells": "{you} questioned {grudge} on the rope before cutting it."}},
			{"label": "Take the boots they left", "does": {"coins": 10, "nerve": -10, "body": {D.CARDIO: 3}, "after": "They fit. That is the worst part.", "tells": "{you} walked on from a hanging tree in someone else’s boots."}}]},
	"well": {"kind": "people", "title": "An inn with one guest", "hint": "A light in the window.",
		"text": "The innkeeper talks the way people do when it has been a while. The one guest has not moved since you came in, and has a good view of the road from {target}’s gate.",
		"options": [
			{"label": "Buy the guest’s story", "price": 14, "does": {"clue": 1, "after": "They used to work there. They show you why they stopped.", "tells": "A stranger at an inn told {you} about {target}."}},
			{"label": "Shift barrels for a bed", "does": {"body": {D.STRENGTH: 5}, "late": 1, "after": "Forty barrels. You count them again in your sleep."}},
			{"label": "Sleep in the stable", "does": {"coins": 4, "nerve": 10, "after": "You find four silver in the straw, and a button."}}]},
	"fever": {"kind": "people", "title": "A village with white doors", "hint": "Paint, still wet.",
		"text": "White on the door means somebody inside is sick. All of the doors are white. A woman at the pump asks whether you can carry water.",
		"options": [
			{"label": "Carry water", "does": {"body": {D.MUSCULAR: 6, D.PAIN_TOLERANCE: 3}, "late": 1, "nerve": 6, "after": "On the second morning, one door is a different color.", "tells": "{you} carried water in a village with white doors."}},
			{"label": "Go around by the hills", "does": {"body": {D.CARDIO: 5}, "after": "From up there you can see all the white at once."}},
			{"label": "Try the empty houses", "does": {"coins": 30, "fact": "looted", "after": "Most of them are not quite empty.", "tells": "{you} robbed the sick."}}]},
	# ── Places that are wrong ──
	"seam": {"kind": "strange", "title": "The seam", "hint": "The road goes under the hill. There is no light.", "foe": {"kind": "jointed"}, "dark": true,
		"text": "Your lamp goes out, and will not be lit. Ahead of you something is coming along the tunnel with its hands on both walls. It is a wide tunnel.",
		"options": [
			{"label": "Go to meet it", "fight": "foe", "won": {"clue": 1, "skill": 4, "after": "You count its elbows by feel, and stop counting. Scratched into the wall at the far end is the name of {target}.", "tells": "{you} walked under a hill and fought {foe} in the dark."}},
			{"label": "Listen for the other tunnel", "open": 1, "does": {"clue": 1, "after": "There is another tunnel. There always was. You pass so close that you can smell its hair.", "tells": "{you} went under a hill, heard what was there, and let it go by."}},
			{"label": "Back out and go over the hill", "does": {"late": 2, "nerve": -6, "after": "It takes two days. At night there is knocking from below."}}]},
	"supper": {"kind": "strange", "title": "A village at supper", "hint": "Every window is lit. Nobody is talking.", "foe": {"kind": "hollow"},
		"text": "They sit at long tables in the street with their spoons lifted. Nobody is breathing. There is one empty chair. As you come closer, {foe} puts down the spoon and stands up.",
		"options": [
			{"label": "Draw your weapon", "armed": true, "fight": "foe", "won": {"coins": 24, "after": "There is straw in the sleeves. The others have not moved, but they are all looking at the empty chair.", "tells": "{you} broke {foe} to pieces in front of a village that did not look up."}},
			{"label": "Put up your fists", "bare": true, "fight": "foe", "won": {"coins": 24, "after": "There is straw in the sleeves. The others have not moved, but they are all looking at the empty chair.", "tells": "{you} broke {foe} to pieces in front of a village that did not look up."}},
			{"label": "Sit down and eat", "does": {"mend": 1, "nerve": -18, "mark": 1, "after": "It is very good. When you look up it is morning, and the tables have been gone for years.", "tells": "{you} sat down to supper with the dead, and ate well."}}]},
	"chapel": {"kind": "strange", "title": "A chapel without windows", "hint": "Somebody inside is counting.", "foe": {"kind": "listener"}, "dark": true,
		"text": "The counting stops when you step in. {foe} is kneeling with their back to you, and tilts their head. “That is a bad knee,” they say. “That is a good heart. Quick, though.”",
		"options": [
			{"label": "Stand and fight", "fight": "foe", "won": {"skill": 4, "nerve": 6, "after": "They had got as far as nine hundred thousand. You find that you know the next number.", "tells": "{you} fought {foe} in a chapel without windows."}},
			{"label": "Hold your breath and cross", "odds": 40, "by": D.CARDIO, "does": {"coins": 20, "after": "Forty steps. The collection box is by the far door, and you need both hands to lift it quietly."},
				"fail": {"fight": "foe", "after": "Your heart gives you away.", "won": {"tells": "{you} tried to hold their breath in front of {foe}, and could not."}}},
			{"label": "Count along", "open": 1, "does": {"clue": 1, "nerve": 10, "after": "You are both very good at it. Near dawn {foe} tells you what the number is for.", "tells": "{you} counted all night with {foe}."}}]},
	"lake": {"kind": "strange", "title": "A lake with no wind on it", "hint": "There are steps going down.", "foe": {"kind": "drowned"},
		"text": "The water is so still that the sky is in it, and the sky in it is the wrong one. {foe} comes up the steps without hurrying, and holds out a hand for whatever it is you owe.",
		"options": [
			{"label": "Owe them nothing", "fight": "foe", "won": {"body": {D.PAIN_TOLERANCE: 4}, "coins": 14, "after": "They go back down the steps the way they came, in more than one trip.", "tells": "{you} owed nothing to {foe}, and proved it at the edge of a lake."}},
			{"label": "Pay", "price": 18, "does": {"nerve": -6, "after": "They count it, wet, and give you change. You do not recognize the king."}},
			{"label": "Ask who put them there", "does": {"clue": 1, "nerve": -12, "mark": 1, "after": "They tell you. They show you with your own hands, and then they let go.", "tells": "{you} asked {foe} who had drowned them, and was told."}}]},
	"door": {"kind": "strange", "title": "A door in a field", "hint": "No house. Just the door.",
		"text": "It is painted green. Somebody has worn the step down with their feet, on the side you are not standing on.",
		"options": [
			{"label": "Open it", "does": {"clue": 1, "nerve": -14, "mark": 1, "after": "There is the field, and the evening, and you with your hand on the door, looking out.", "tells": "{you} opened a door in a field and saw who was on the other side."}},
			{"label": "Nail it shut", "does": {"body": {D.STRENGTH: 4}, "nerve": 8, "after": "You use every nail there is. As you walk off, someone begins to pull them out, one at a time."}},
			{"label": "Knock, and wait", "open": 1, "does": {"skill": 8, "after": "Someone knocks back in the same rhythm, a little better. You go on like that for an hour, and you learn from it."}}]},
	"footprints": {"kind": "strange", "title": "Your own footprints", "hint": "Ahead of you, and fresh.",
		"text": "Same boots, same drag of the left heel. They come out of the wet sand from nowhere and go on ahead. Beside them is a second set, barefoot, that starts a little later.",
		"options": [
			{"label": "Follow them", "does": {"clue": 1, "late": 1, "nerve": -8, "after": "They stop in front of {target}’s gate. They do not turn back. You do.", "tells": "{you} followed their own footprints to a gate, and did not like where they stopped."}},
			{"label": "Step where they stepped", "does": {"body": {D.COORDINATION: 5, D.REFLEXES: 3}, "nerve": -8, "after": "Whoever it was fought somebody here, and won. You learn it foot by foot."}},
			{"label": "Walk in the water", "does": {"late": 1, "after": "It takes longer. You come out a good way down the shore, and there is only one set again."}}]},
	"hands": {"kind": "strange", "title": "A stall at the crossroads", "hint": "A lamp, and a great many gloves.",
		"text": "They are not gloves. “All given freely,” says the seller, who is wearing several. “This pair fought in the siege. That pair played the organ. What have you got that you would not miss?”",
		"options": [
			{"label": "Take the soldier’s hands", "does": {"skill": 12, "nerve": -16, "mark": 1, "after": "They go on over your own. By morning you cannot find the seam.", "tells": "{you} took a dead soldier’s hands at a crossroads, and was better for it."}},
			{"label": "Sell a summer", "does": {"coins": 45, "nerve": -10, "after": "You had a good one, apparently. You have the silver, and you have to take their word for it.", "tells": "{you} sold a summer, and never knew which."}},
			{"label": "Keep what you have", "does": {"nerve": 6, "after": "“Everyone says that,” says the seller, and turns the lamp down."}}]},
	"choir": {"kind": "strange", "title": "Singing, underneath", "hint": "It comes up through your boots.", "foe": {"kind": "any"},
		"text": "Forty voices or so, under the road, and very beautiful. There is a hatch. {foe} is sitting on it, and would like you to sing something first.",
		"options": [
			{"label": "Move them off it", "fight": "foe", "won": {"clue": 1, "nerve": 6, "after": "You lift the hatch. It is a hole as deep as your arm, with a shoe in it. The singing goes on.", "tells": "{you} beat {foe} for the right to look into a hole."}},
			{"label": "Sing", "odds": 55, "by": D.PAIN_TOLERANCE, "does": {"nerve": 16, "after": "You sing what you were sung. They know all the words, even the ones your family made up.", "tells": "{you} sang to whatever is under the road, and it sang back."},
				"fail": {"nerve": -14, "after": "You forget the second verse. Forty voices wait, politely, until you go."}}]},
	"pilgrims": {"kind": "strange", "title": "People walking backward", "hint": "Hundreds of them, very quiet.", "when": ["seeker"],
		"text": "They hold on to each other’s coats and never look where they are going. “We saw it,” one of them tells you as they pass. “We thought it better to keep an eye on it.”",
		"options": [
			{"label": "Look where they are looking", "does": {"clue": 1, "nerve": -12, "mark": 1, "after": "There is nothing there. It takes you most of the day to understand that this is what they mean.", "tells": "{you} looked where the pilgrims were looking."}},
			{"label": "Walk with them for a day", "does": {"clue": 1, "late": 1, "body": {D.CARDIO: 3}, "after": "You hold a stranger’s coat, and someone holds yours. Nobody falls.", "tells": "{you} walked backward for a day, holding a stranger’s coat."}},
			{"label": "Push through", "does": {"nerve": 4, "after": "They let you by. Every one of them pats you on the arm."}}]},
	"returned": {"kind": "strange", "title": "{spared}, again", "hint": "You let them live. Somebody did not.", "foe": {"role": "spared", "kind": "hollow"}, "when": ["spared"],
		"text": "{spared} is standing in the road where the two of you met, in the same clothes. They do everything they did that day, in the same order, and wait for you to do the same.",
		"options": [
			{"label": "End it this time", "fight": "spared", "won": {"nerve": -6, "after": "There is straw where you cut them. They look relieved, as far as straw can.", "tells": "{spared}, whom {you} had spared, came back empty, and had to be finished."}},
			{"label": "Spare them again", "does": {"fate": {"spared": "gone"}, "nerve": 10, "after": "You say what you said. They go the way they went. You have the feeling this has been done many times.", "tells": "{you} spared {spared} a second time, or possibly a hundredth."}}]},
	"voice": {"kind": "strange", "title": "{loved}’s voice", "hint": "From somewhere below the road.", "foe": {"kind": "listener"}, "when": ["loved"], "dark": true,
		"text": "It says your name the way only {loved} says it. There is a crack in the rock, wide enough if you breathe out. It says your name again, exactly the same.",
		"options": [
			{"label": "Go in", "fight": "foe", "won": {"clue": 1, "nerve": 6, "after": "{foe} has {loved}’s scarf. They had been practicing the voice. {loved} has been here, and was alive.", "tells": "{you} followed {loved}’s voice into a crack in the rock, and it was not {loved}."}},
			{"label": "Ask it something only {loved} knows", "does": {"nerve": -10, "mark": 1, "after": "There is a long silence. Then it asks you to tell it."}},
			{"label": "Say you know it is not them", "open": 1, "does": {"clue": 1, "nerve": 8, "after": "“No,” it says, in its own voice. “But they came by here,” and it tells you when.", "tells": "{you} asked the thing with {loved}’s voice where {loved} had gone, and it knew."}}]},
}

const PLACES := ["Harrow", "Saltgate", "Nine Wells", "Lowmarket", "Candlewick", "Osier Ferry", "Grey Stairs", "Tallow Cross", "Underhill", "Quillon", "Marrowby", "The Shambles"]
const OPENERS := ["Nobody remembers the year", "It was raining, or it should have been", "They set out on foot", "They told nobody they were leaving"]
## Last lines, for everyone who is still around: what must be true, and the line.
const LAST := [
	[["loyal", "teacher"], "{teacher} grew old, and never heard about the drawing."],
	[["sold", "teacher"], "Nobody ever heard what became of {teacher}."],
	[["walked", "shadow", "!settled"], "{shadow} is still waiting."],
	[["thanked"], "There is a goat scratched above the door of an armorer’s yard. Nobody there will say why."],
	[["spared"], "{spared} lived a long time, and told the story differently."],
	[["looted"], "The spoons were never found."],
	[["opened"], "They always knew who was at the door before it was knocked on."],
	[["strange", "!opened", "!hardened"], "They always slept with a lamp lit."],
	[["hardened"], "Nothing frightened them again. Very little did anything else, either."],
]
## How a life ends on the road.
const DEATHS := ["{you} fell to {foe}, and the road went on without them.", "{foe} was the last one {you} ever fought.", "{you} did not get up from the fight with {foe}."]
