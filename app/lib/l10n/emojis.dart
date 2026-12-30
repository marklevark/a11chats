// Erzeugt von scripts/emojis.py aus Unicode Emoji 15.1 und CLDR 48.0.0, nicht von Hand ändern.
// © Unicode, Inc., Unicode License v3, https://www.unicode.org/license.txt

/// Emojis je Gruppe. Nach | folgt die Vorlage mit Hautton, der Ton steht dort als ~.
const emojiGroups = <String, String>{
  'Smileys & Emotion':
      '😀 😃 😄 😁 😆 😅 🤣 😂 🙂 🙃 🫠 😉 😊 😇 🥰 😍 '
      '🤩 😘 😗 ☺️ 😚 😙 🥲 😋 😛 😜 🤪 😝 🤑 🤗 🤭 🫢 '
      '🫣 🤫 🤔 🫡 🤐 🤨 😐 😑 😶 🫥 😶‍🌫️ 😏 😒 🙄 😬 😮‍💨 '
      '🤥 🫨 🙂‍↔️ 🙂‍↕️ 😌 😔 😪 🤤 😴 😷 🤒 🤕 🤢 🤮 🤧 🥵 '
      '🥶 🥴 😵 😵‍💫 🤯 🤠 🥳 🥸 😎 🤓 🧐 😕 🫤 😟 🙁 ☹️ '
      '😮 😯 😲 😳 🥺 🥹 😦 😧 😨 😰 😥 😢 😭 😱 😖 😣 '
      '😞 😓 😩 😫 🥱 😤 😡 😠 🤬 😈 👿 💀 ☠️ 💩 🤡 👹 '
      '👺 👻 👽 👾 🤖 😺 😸 😹 😻 😼 😽 🙀 😿 😾 🙈 🙉 '
      '🙊 💌 💘 💝 💖 💗 💓 💞 💕 💟 ❣️ 💔 ❤️‍🔥 ❤️‍🩹 ❤️ 🩷 '
      '🧡 💛 💚 💙 🩵 💜 🤎 🖤 🩶 🤍 💋 💯 💢 💥 💫 💦 '
      '💨 🕳️ 💬 👁️‍🗨️ 🗨️ 🗯️ 💭 💤',
  'People & Body':
      '👋|👋~ 🤚|🤚~ 🖐️|🖐~ ✋|✋~ 🖖|🖖~ 🫱|🫱~ 🫲|🫲~ 🫳|🫳~ 🫴|🫴~ 🫷|🫷~ 🫸|🫸~ 👌|👌~ 🤌|🤌~ 🤏|🤏~ ✌️|✌~ 🤞|🤞~ '
      '🫰|🫰~ 🤟|🤟~ 🤘|🤘~ 🤙|🤙~ 👈|👈~ 👉|👉~ 👆|👆~ 🖕|🖕~ 👇|👇~ ☝️|☝~ 🫵|🫵~ 👍|👍~ 👎|👎~ ✊|✊~ 👊|👊~ 🤛|🤛~ '
      '🤜|🤜~ 👏|👏~ 🙌|🙌~ 🫶|🫶~ 👐|👐~ 🤲|🤲~ 🤝|🤝~ 🙏|🙏~ ✍️|✍~ 💅|💅~ 🤳|🤳~ 💪|💪~ 🦾 🦿 🦵|🦵~ 🦶|🦶~ '
      '👂|👂~ 🦻|🦻~ 👃|👃~ 🧠 🫀 🫁 🦷 🦴 👀 👁️ 👅 👄 🫦 👶|👶~ 🧒|🧒~ 👦|👦~ '
      '👧|👧~ 🧑|🧑~ 👱|👱~ 👨|👨~ 🧔|🧔~ 🧔‍♂️|🧔~‍♂️ 🧔‍♀️|🧔~‍♀️ 👨‍🦰|👨~‍🦰 👨‍🦱|👨~‍🦱 👨‍🦳|👨~‍🦳 👨‍🦲|👨~‍🦲 👩|👩~ 👩‍🦰|👩~‍🦰 🧑‍🦰|🧑~‍🦰 👩‍🦱|👩~‍🦱 🧑‍🦱|🧑~‍🦱 '
      '👩‍🦳|👩~‍🦳 🧑‍🦳|🧑~‍🦳 👩‍🦲|👩~‍🦲 🧑‍🦲|🧑~‍🦲 👱‍♀️|👱~‍♀️ 👱‍♂️|👱~‍♂️ 🧓|🧓~ 👴|👴~ 👵|👵~ 🙍|🙍~ 🙍‍♂️|🙍~‍♂️ 🙍‍♀️|🙍~‍♀️ 🙎|🙎~ 🙎‍♂️|🙎~‍♂️ 🙎‍♀️|🙎~‍♀️ 🙅|🙅~ '
      '🙅‍♂️|🙅~‍♂️ 🙅‍♀️|🙅~‍♀️ 🙆|🙆~ 🙆‍♂️|🙆~‍♂️ 🙆‍♀️|🙆~‍♀️ 💁|💁~ 💁‍♂️|💁~‍♂️ 💁‍♀️|💁~‍♀️ 🙋|🙋~ 🙋‍♂️|🙋~‍♂️ 🙋‍♀️|🙋~‍♀️ 🧏|🧏~ 🧏‍♂️|🧏~‍♂️ 🧏‍♀️|🧏~‍♀️ 🙇|🙇~ 🙇‍♂️|🙇~‍♂️ '
      '🙇‍♀️|🙇~‍♀️ 🤦|🤦~ 🤦‍♂️|🤦~‍♂️ 🤦‍♀️|🤦~‍♀️ 🤷|🤷~ 🤷‍♂️|🤷~‍♂️ 🤷‍♀️|🤷~‍♀️ 🧑‍⚕️|🧑~‍⚕️ 👨‍⚕️|👨~‍⚕️ 👩‍⚕️|👩~‍⚕️ 🧑‍🎓|🧑~‍🎓 👨‍🎓|👨~‍🎓 👩‍🎓|👩~‍🎓 🧑‍🏫|🧑~‍🏫 👨‍🏫|👨~‍🏫 👩‍🏫|👩~‍🏫 '
      '🧑‍⚖️|🧑~‍⚖️ 👨‍⚖️|👨~‍⚖️ 👩‍⚖️|👩~‍⚖️ 🧑‍🌾|🧑~‍🌾 👨‍🌾|👨~‍🌾 👩‍🌾|👩~‍🌾 🧑‍🍳|🧑~‍🍳 👨‍🍳|👨~‍🍳 👩‍🍳|👩~‍🍳 🧑‍🔧|🧑~‍🔧 👨‍🔧|👨~‍🔧 👩‍🔧|👩~‍🔧 🧑‍🏭|🧑~‍🏭 👨‍🏭|👨~‍🏭 👩‍🏭|👩~‍🏭 🧑‍💼|🧑~‍💼 '
      '👨‍💼|👨~‍💼 👩‍💼|👩~‍💼 🧑‍🔬|🧑~‍🔬 👨‍🔬|👨~‍🔬 👩‍🔬|👩~‍🔬 🧑‍💻|🧑~‍💻 👨‍💻|👨~‍💻 👩‍💻|👩~‍💻 🧑‍🎤|🧑~‍🎤 👨‍🎤|👨~‍🎤 👩‍🎤|👩~‍🎤 🧑‍🎨|🧑~‍🎨 👨‍🎨|👨~‍🎨 👩‍🎨|👩~‍🎨 🧑‍✈️|🧑~‍✈️ 👨‍✈️|👨~‍✈️ '
      '👩‍✈️|👩~‍✈️ 🧑‍🚀|🧑~‍🚀 👨‍🚀|👨~‍🚀 👩‍🚀|👩~‍🚀 🧑‍🚒|🧑~‍🚒 👨‍🚒|👨~‍🚒 👩‍🚒|👩~‍🚒 👮|👮~ 👮‍♂️|👮~‍♂️ 👮‍♀️|👮~‍♀️ 🕵️|🕵~ 🕵️‍♂️|🕵~‍♂️ 🕵️‍♀️|🕵~‍♀️ 💂|💂~ 💂‍♂️|💂~‍♂️ 💂‍♀️|💂~‍♀️ '
      '🥷|🥷~ 👷|👷~ 👷‍♂️|👷~‍♂️ 👷‍♀️|👷~‍♀️ 🫅|🫅~ 🤴|🤴~ 👸|👸~ 👳|👳~ 👳‍♂️|👳~‍♂️ 👳‍♀️|👳~‍♀️ 👲|👲~ 🧕|🧕~ 🤵|🤵~ 🤵‍♂️|🤵~‍♂️ 🤵‍♀️|🤵~‍♀️ 👰|👰~ '
      '👰‍♂️|👰~‍♂️ 👰‍♀️|👰~‍♀️ 🤰|🤰~ 🫃|🫃~ 🫄|🫄~ 🤱|🤱~ 👩‍🍼|👩~‍🍼 👨‍🍼|👨~‍🍼 🧑‍🍼|🧑~‍🍼 👼|👼~ 🎅|🎅~ 🤶|🤶~ 🧑‍🎄|🧑~‍🎄 🦸|🦸~ 🦸‍♂️|🦸~‍♂️ 🦸‍♀️|🦸~‍♀️ '
      '🦹|🦹~ 🦹‍♂️|🦹~‍♂️ 🦹‍♀️|🦹~‍♀️ 🧙|🧙~ 🧙‍♂️|🧙~‍♂️ 🧙‍♀️|🧙~‍♀️ 🧚|🧚~ 🧚‍♂️|🧚~‍♂️ 🧚‍♀️|🧚~‍♀️ 🧛|🧛~ 🧛‍♂️|🧛~‍♂️ 🧛‍♀️|🧛~‍♀️ 🧜|🧜~ 🧜‍♂️|🧜~‍♂️ 🧜‍♀️|🧜~‍♀️ 🧝|🧝~ '
      '🧝‍♂️|🧝~‍♂️ 🧝‍♀️|🧝~‍♀️ 🧞 🧞‍♂️ 🧞‍♀️ 🧟 🧟‍♂️ 🧟‍♀️ 🧌 💆|💆~ 💆‍♂️|💆~‍♂️ 💆‍♀️|💆~‍♀️ 💇|💇~ 💇‍♂️|💇~‍♂️ 💇‍♀️|💇~‍♀️ 🚶|🚶~ '
      '🚶‍♂️|🚶~‍♂️ 🚶‍♀️|🚶~‍♀️ 🚶‍➡️|🚶~‍➡️ 🚶‍♀️‍➡️|🚶~‍♀️‍➡️ 🚶‍♂️‍➡️|🚶~‍♂️‍➡️ 🧍|🧍~ 🧍‍♂️|🧍~‍♂️ 🧍‍♀️|🧍~‍♀️ 🧎|🧎~ 🧎‍♂️|🧎~‍♂️ 🧎‍♀️|🧎~‍♀️ 🧎‍➡️|🧎~‍➡️ 🧎‍♀️‍➡️|🧎~‍♀️‍➡️ 🧎‍♂️‍➡️|🧎~‍♂️‍➡️ 🧑‍🦯|🧑~‍🦯 🧑‍🦯‍➡️|🧑~‍🦯‍➡️ '
      '👨‍🦯|👨~‍🦯 👨‍🦯‍➡️|👨~‍🦯‍➡️ 👩‍🦯|👩~‍🦯 👩‍🦯‍➡️|👩~‍🦯‍➡️ 🧑‍🦼|🧑~‍🦼 🧑‍🦼‍➡️|🧑~‍🦼‍➡️ 👨‍🦼|👨~‍🦼 👨‍🦼‍➡️|👨~‍🦼‍➡️ 👩‍🦼|👩~‍🦼 👩‍🦼‍➡️|👩~‍🦼‍➡️ 🧑‍🦽|🧑~‍🦽 🧑‍🦽‍➡️|🧑~‍🦽‍➡️ 👨‍🦽|👨~‍🦽 👨‍🦽‍➡️|👨~‍🦽‍➡️ 👩‍🦽|👩~‍🦽 👩‍🦽‍➡️|👩~‍🦽‍➡️ '
      '🏃|🏃~ 🏃‍♂️|🏃~‍♂️ 🏃‍♀️|🏃~‍♀️ 🏃‍➡️|🏃~‍➡️ 🏃‍♀️‍➡️|🏃~‍♀️‍➡️ 🏃‍♂️‍➡️|🏃~‍♂️‍➡️ 💃|💃~ 🕺|🕺~ 🕴️|🕴~ 👯 👯‍♂️ 👯‍♀️ 🧖|🧖~ 🧖‍♂️|🧖~‍♂️ 🧖‍♀️|🧖~‍♀️ 🧗|🧗~ '
      '🧗‍♂️|🧗~‍♂️ 🧗‍♀️|🧗~‍♀️ 🤺 🏇|🏇~ ⛷️ 🏂|🏂~ 🏌️|🏌~ 🏌️‍♂️|🏌~‍♂️ 🏌️‍♀️|🏌~‍♀️ 🏄|🏄~ 🏄‍♂️|🏄~‍♂️ 🏄‍♀️|🏄~‍♀️ 🚣|🚣~ 🚣‍♂️|🚣~‍♂️ 🚣‍♀️|🚣~‍♀️ 🏊|🏊~ '
      '🏊‍♂️|🏊~‍♂️ 🏊‍♀️|🏊~‍♀️ ⛹️|⛹~ ⛹️‍♂️|⛹~‍♂️ ⛹️‍♀️|⛹~‍♀️ 🏋️|🏋~ 🏋️‍♂️|🏋~‍♂️ 🏋️‍♀️|🏋~‍♀️ 🚴|🚴~ 🚴‍♂️|🚴~‍♂️ 🚴‍♀️|🚴~‍♀️ 🚵|🚵~ 🚵‍♂️|🚵~‍♂️ 🚵‍♀️|🚵~‍♀️ 🤸|🤸~ 🤸‍♂️|🤸~‍♂️ '
      '🤸‍♀️|🤸~‍♀️ 🤼 🤼‍♂️ 🤼‍♀️ 🤽|🤽~ 🤽‍♂️|🤽~‍♂️ 🤽‍♀️|🤽~‍♀️ 🤾|🤾~ 🤾‍♂️|🤾~‍♂️ 🤾‍♀️|🤾~‍♀️ 🤹|🤹~ 🤹‍♂️|🤹~‍♂️ 🤹‍♀️|🤹~‍♀️ 🧘|🧘~ 🧘‍♂️|🧘~‍♂️ 🧘‍♀️|🧘~‍♀️ '
      '🛀|🛀~ 🛌|🛌~ 🧑‍🤝‍🧑|🧑~‍🤝‍🧑~ 👭|👭~ 👫|👫~ 👬|👬~ 💏|💏~ 👩‍❤️‍💋‍👨|👩~‍❤️‍💋‍👨~ 👨‍❤️‍💋‍👨|👨~‍❤️‍💋‍👨~ 👩‍❤️‍💋‍👩|👩~‍❤️‍💋‍👩~ 💑|💑~ 👩‍❤️‍👨|👩~‍❤️‍👨~ 👨‍❤️‍👨|👨~‍❤️‍👨~ 👩‍❤️‍👩|👩~‍❤️‍👩~ 👨‍👩‍👦 👨‍👩‍👧 '
      '👨‍👩‍👧‍👦 👨‍👩‍👦‍👦 👨‍👩‍👧‍👧 👨‍👨‍👦 👨‍👨‍👧 👨‍👨‍👧‍👦 👨‍👨‍👦‍👦 👨‍👨‍👧‍👧 👩‍👩‍👦 👩‍👩‍👧 👩‍👩‍👧‍👦 👩‍👩‍👦‍👦 👩‍👩‍👧‍👧 👨‍👦 👨‍👦‍👦 👨‍👧 '
      '👨‍👧‍👦 👨‍👧‍👧 👩‍👦 👩‍👦‍👦 👩‍👧 👩‍👧‍👦 👩‍👧‍👧 🗣️ 👤 👥 🫂 👪 🧑‍🧑‍🧒 🧑‍🧑‍🧒‍🧒 🧑‍🧒 🧑‍🧒‍🧒 '
      '👣',
  'Animals & Nature':
      '🐵 🐒 🦍 🦧 🐶 🐕 🦮 🐕‍🦺 🐩 🐺 🦊 🦝 🐱 🐈 🐈‍⬛ 🦁 '
      '🐯 🐅 🐆 🐴 🫎 🫏 🐎 🦄 🦓 🦌 🦬 🐮 🐂 🐃 🐄 🐷 '
      '🐖 🐗 🐽 🐏 🐑 🐐 🐪 🐫 🦙 🦒 🐘 🦣 🦏 🦛 🐭 🐁 '
      '🐀 🐹 🐰 🐇 🐿️ 🦫 🦔 🦇 🐻 🐻‍❄️ 🐨 🐼 🦥 🦦 🦨 🦘 '
      '🦡 🐾 🦃 🐔 🐓 🐣 🐤 🐥 🐦 🐧 🕊️ 🦅 🦆 🦢 🦉 🦤 '
      '🪶 🦩 🦚 🦜 🪽 🐦‍⬛ 🪿 🐦‍🔥 🐸 🐊 🐢 🦎 🐍 🐲 🐉 🦕 '
      '🦖 🐳 🐋 🐬 🦭 🐟 🐠 🐡 🦈 🐙 🐚 🪸 🪼 🐌 🦋 🐛 '
      '🐜 🐝 🪲 🐞 🦗 🪳 🕷️ 🕸️ 🦂 🦟 🪰 🪱 🦠 💐 🌸 💮 '
      '🪷 🏵️ 🌹 🥀 🌺 🌻 🌼 🌷 🪻 🌱 🪴 🌲 🌳 🌴 🌵 🌾 '
      '🌿 ☘️ 🍀 🍁 🍂 🍃 🪹 🪺 🍄',
  'Food & Drink':
      '🍇 🍈 🍉 🍊 🍋 🍋‍🟩 🍌 🍍 🥭 🍎 🍏 🍐 🍑 🍒 🍓 🫐 '
      '🥝 🍅 🫒 🥥 🥑 🍆 🥔 🥕 🌽 🌶️ 🫑 🥒 🥬 🥦 🧄 🧅 '
      '🥜 🫘 🌰 🫚 🫛 🍄‍🟫 🍞 🥐 🥖 🫓 🥨 🥯 🥞 🧇 🧀 🍖 '
      '🍗 🥩 🥓 🍔 🍟 🍕 🌭 🥪 🌮 🌯 🫔 🥙 🧆 🥚 🍳 🥘 '
      '🍲 🫕 🥣 🥗 🍿 🧈 🧂 🥫 🍱 🍘 🍙 🍚 🍛 🍜 🍝 🍠 '
      '🍢 🍣 🍤 🍥 🥮 🍡 🥟 🥠 🥡 🦀 🦞 🦐 🦑 🦪 🍦 🍧 '
      '🍨 🍩 🍪 🎂 🍰 🧁 🥧 🍫 🍬 🍭 🍮 🍯 🍼 🥛 ☕ 🫖 '
      '🍵 🍶 🍾 🍷 🍸 🍹 🍺 🍻 🥂 🥃 🫗 🥤 🧋 🧃 🧉 🧊 '
      '🥢 🍽️ 🍴 🥄 🔪 🫙 🏺',
  'Travel & Places':
      '🌍 🌎 🌏 🌐 🗺️ 🗾 🧭 🏔️ ⛰️ 🌋 🗻 🏕️ 🏖️ 🏜️ 🏝️ 🏞️ '
      '🏟️ 🏛️ 🏗️ 🧱 🪨 🪵 🛖 🏘️ 🏚️ 🏠 🏡 🏢 🏣 🏤 🏥 🏦 '
      '🏨 🏩 🏪 🏫 🏬 🏭 🏯 🏰 💒 🗼 🗽 ⛪ 🕌 🛕 🕍 ⛩️ '
      '🕋 ⛲ ⛺ 🌁 🌃 🏙️ 🌄 🌅 🌆 🌇 🌉 ♨️ 🎠 🛝 🎡 🎢 '
      '💈 🎪 🚂 🚃 🚄 🚅 🚆 🚇 🚈 🚉 🚊 🚝 🚞 🚋 🚌 🚍 '
      '🚎 🚐 🚑 🚒 🚓 🚔 🚕 🚖 🚗 🚘 🚙 🛻 🚚 🚛 🚜 🏎️ '
      '🏍️ 🛵 🦽 🦼 🛺 🚲 🛴 🛹 🛼 🚏 🛣️ 🛤️ 🛢️ ⛽ 🛞 🚨 '
      '🚥 🚦 🛑 🚧 ⚓ 🛟 ⛵ 🛶 🚤 🛳️ ⛴️ 🛥️ 🚢 ✈️ 🛩️ 🛫 '
      '🛬 🪂 💺 🚁 🚟 🚠 🚡 🛰️ 🚀 🛸 🛎️ 🧳 ⌛ ⏳ ⌚ ⏰ '
      '⏱️ ⏲️ 🕰️ 🕛 🕧 🕐 🕜 🕑 🕝 🕒 🕞 🕓 🕟 🕔 🕠 🕕 '
      '🕡 🕖 🕢 🕗 🕣 🕘 🕤 🕙 🕥 🕚 🕦 🌑 🌒 🌓 🌔 🌕 '
      '🌖 🌗 🌘 🌙 🌚 🌛 🌜 🌡️ ☀️ 🌝 🌞 🪐 ⭐ 🌟 🌠 🌌 '
      '☁️ ⛅ ⛈️ 🌤️ 🌥️ 🌦️ 🌧️ 🌨️ 🌩️ 🌪️ 🌫️ 🌬️ 🌀 🌈 🌂 ☂️ '
      '☔ ⛱️ ⚡ ❄️ ☃️ ⛄ ☄️ 🔥 💧 🌊',
  'Activities':
      '🎃 🎄 🎆 🎇 🧨 ✨ 🎈 🎉 🎊 🎋 🎍 🎎 🎏 🎐 🎑 🧧 '
      '🎀 🎁 🎗️ 🎟️ 🎫 🎖️ 🏆 🏅 🥇 🥈 🥉 ⚽ ⚾ 🥎 🏀 🏐 '
      '🏈 🏉 🎾 🥏 🎳 🏏 🏑 🏒 🥍 🏓 🏸 🥊 🥋 🥅 ⛳ ⛸️ '
      '🎣 🤿 🎽 🎿 🛷 🥌 🎯 🪀 🪁 🔫 🎱 🔮 🪄 🎮 🕹️ 🎰 '
      '🎲 🧩 🧸 🪅 🪩 🪆 ♠️ ♥️ ♦️ ♣️ ♟️ 🃏 🀄 🎴 🎭 🖼️ '
      '🎨 🧵 🪡 🧶 🪢',
  'Objects':
      '👓 🕶️ 🥽 🥼 🦺 👔 👕 👖 🧣 🧤 🧥 🧦 👗 👘 🥻 🩱 '
      '🩲 🩳 👙 👚 🪭 👛 👜 👝 🛍️ 🎒 🩴 👞 👟 🥾 🥿 👠 '
      '👡 🩰 👢 🪮 👑 👒 🎩 🎓 🧢 🪖 ⛑️ 📿 💄 💍 💎 🔇 '
      '🔈 🔉 🔊 📢 📣 📯 🔔 🔕 🎼 🎵 🎶 🎙️ 🎚️ 🎛️ 🎤 🎧 '
      '📻 🎷 🪗 🎸 🎹 🎺 🎻 🪕 🥁 🪘 🪇 🪈 📱 📲 ☎️ 📞 '
      '📟 📠 🔋 🪫 🔌 💻 🖥️ 🖨️ ⌨️ 🖱️ 🖲️ 💽 💾 💿 📀 🧮 '
      '🎥 🎞️ 📽️ 🎬 📺 📷 📸 📹 📼 🔍 🔎 🕯️ 💡 🔦 🏮 🪔 '
      '📔 📕 📖 📗 📘 📙 📚 📓 📒 📃 📜 📄 📰 🗞️ 📑 🔖 '
      '🏷️ 💰 🪙 💴 💵 💶 💷 💸 💳 🧾 💹 ✉️ 📧 📨 📩 📤 '
      '📥 📦 📫 📪 📬 📭 📮 🗳️ ✏️ ✒️ 🖋️ 🖊️ 🖌️ 🖍️ 📝 💼 '
      '📁 📂 🗂️ 📅 📆 🗒️ 🗓️ 📇 📈 📉 📊 📋 📌 📍 📎 🖇️ '
      '📏 📐 ✂️ 🗃️ 🗄️ 🗑️ 🔒 🔓 🔏 🔐 🔑 🗝️ 🔨 🪓 ⛏️ ⚒️ '
      '🛠️ 🗡️ ⚔️ 💣 🪃 🏹 🛡️ 🪚 🔧 🪛 🔩 ⚙️ 🗜️ ⚖️ 🦯 🔗 '
      '⛓️‍💥 ⛓️ 🪝 🧰 🧲 🪜 ⚗️ 🧪 🧫 🧬 🔬 🔭 📡 💉 🩸 💊 '
      '🩹 🩼 🩺 🩻 🚪 🛗 🪞 🪟 🛏️ 🛋️ 🪑 🚽 🪠 🚿 🛁 🪤 '
      '🪒 🧴 🧷 🧹 🧺 🧻 🪣 🧼 🫧 🪥 🧽 🧯 🛒 🚬 ⚰️ 🪦 '
      '⚱️ 🧿 🪬 🗿 🪧 🪪',
  'Symbols':
      '🏧 🚮 🚰 ♿ 🚹 🚺 🚻 🚼 🚾 🛂 🛃 🛄 🛅 ⚠️ 🚸 ⛔ '
      '🚫 🚳 🚭 🚯 🚱 🚷 📵 🔞 ☢️ ☣️ ⬆️ ↗️ ➡️ ↘️ ⬇️ ↙️ '
      '⬅️ ↖️ ↕️ ↔️ ↩️ ↪️ ⤴️ ⤵️ 🔃 🔄 🔙 🔚 🔛 🔜 🔝 🛐 '
      '⚛️ 🕉️ ✡️ ☸️ ☯️ ✝️ ☦️ ☪️ ☮️ 🕎 🔯 🪯 ♈ ♉ ♊ ♋ '
      '♌ ♍ ♎ ♏ ♐ ♑ ♒ ♓ ⛎ 🔀 🔁 🔂 ▶️ ⏩ ⏭️ ⏯️ '
      '◀️ ⏪ ⏮️ 🔼 ⏫ 🔽 ⏬ ⏸️ ⏹️ ⏺️ ⏏️ 🎦 🔅 🔆 📶 🛜 '
      '📳 📴 ♀️ ♂️ ⚧️ ✖️ ➕ ➖ ➗ 🟰 ♾️ ‼️ ⁉️ ❓ ❔ ❕ '
      '❗ 〰️ 💱 💲 ⚕️ ♻️ ⚜️ 🔱 📛 🔰 ⭕ ✅ ☑️ ✔️ ❌ ❎ '
      '➰ ➿ 〽️ ✳️ ✴️ ❇️ ©️ ®️ ™️ #️⃣ *️⃣ 0️⃣ 1️⃣ 2️⃣ 3️⃣ 4️⃣ '
      '5️⃣ 6️⃣ 7️⃣ 8️⃣ 9️⃣ 🔟 🔠 🔡 🔢 🔣 🔤 🅰️ 🆎 🅱️ 🆑 🆒 '
      '🆓 ℹ️ 🆔 Ⓜ️ 🆕 🆖 🅾️ 🆗 🅿️ 🆘 🆙 🆚 🈁 🈂️ 🈷️ 🈶 '
      '🈯 🉐 🈹 🈚 🈲 🉑 🈸 🈴 🈳 ㊗️ ㊙️ 🈺 🈵 🔴 🟠 🟡 '
      '🟢 🔵 🟣 🟤 ⚫ ⚪ 🟥 🟧 🟨 🟩 🟦 🟪 🟫 ⬛ ⬜ ◼️ '
      '◻️ ◾ ◽ ▪️ ▫️ 🔶 🔷 🔸 🔹 🔺 🔻 💠 🔘 🔳 🔲',
  'Flags':
      '🏁 🚩 🎌 🏴 🏳️ 🏳️‍🌈 🏳️‍⚧️ 🏴‍☠️ 🇦🇨 🇦🇩 🇦🇪 🇦🇫 🇦🇬 🇦🇮 🇦🇱 🇦🇲 '
      '🇦🇴 🇦🇶 🇦🇷 🇦🇸 🇦🇹 🇦🇺 🇦🇼 🇦🇽 🇦🇿 🇧🇦 🇧🇧 🇧🇩 🇧🇪 🇧🇫 🇧🇬 🇧🇭 '
      '🇧🇮 🇧🇯 🇧🇱 🇧🇲 🇧🇳 🇧🇴 🇧🇶 🇧🇷 🇧🇸 🇧🇹 🇧🇻 🇧🇼 🇧🇾 🇧🇿 🇨🇦 🇨🇨 '
      '🇨🇩 🇨🇫 🇨🇬 🇨🇭 🇨🇮 🇨🇰 🇨🇱 🇨🇲 🇨🇳 🇨🇴 🇨🇵 🇨🇷 🇨🇺 🇨🇻 🇨🇼 🇨🇽 '
      '🇨🇾 🇨🇿 🇩🇪 🇩🇬 🇩🇯 🇩🇰 🇩🇲 🇩🇴 🇩🇿 🇪🇦 🇪🇨 🇪🇪 🇪🇬 🇪🇭 🇪🇷 🇪🇸 '
      '🇪🇹 🇪🇺 🇫🇮 🇫🇯 🇫🇰 🇫🇲 🇫🇴 🇫🇷 🇬🇦 🇬🇧 🇬🇩 🇬🇪 🇬🇫 🇬🇬 🇬🇭 🇬🇮 '
      '🇬🇱 🇬🇲 🇬🇳 🇬🇵 🇬🇶 🇬🇷 🇬🇸 🇬🇹 🇬🇺 🇬🇼 🇬🇾 🇭🇰 🇭🇲 🇭🇳 🇭🇷 🇭🇹 '
      '🇭🇺 🇮🇨 🇮🇩 🇮🇪 🇮🇱 🇮🇲 🇮🇳 🇮🇴 🇮🇶 🇮🇷 🇮🇸 🇮🇹 🇯🇪 🇯🇲 🇯🇴 🇯🇵 '
      '🇰🇪 🇰🇬 🇰🇭 🇰🇮 🇰🇲 🇰🇳 🇰🇵 🇰🇷 🇰🇼 🇰🇾 🇰🇿 🇱🇦 🇱🇧 🇱🇨 🇱🇮 🇱🇰 '
      '🇱🇷 🇱🇸 🇱🇹 🇱🇺 🇱🇻 🇱🇾 🇲🇦 🇲🇨 🇲🇩 🇲🇪 🇲🇫 🇲🇬 🇲🇭 🇲🇰 🇲🇱 🇲🇲 '
      '🇲🇳 🇲🇴 🇲🇵 🇲🇶 🇲🇷 🇲🇸 🇲🇹 🇲🇺 🇲🇻 🇲🇼 🇲🇽 🇲🇾 🇲🇿 🇳🇦 🇳🇨 🇳🇪 '
      '🇳🇫 🇳🇬 🇳🇮 🇳🇱 🇳🇴 🇳🇵 🇳🇷 🇳🇺 🇳🇿 🇴🇲 🇵🇦 🇵🇪 🇵🇫 🇵🇬 🇵🇭 🇵🇰 '
      '🇵🇱 🇵🇲 🇵🇳 🇵🇷 🇵🇸 🇵🇹 🇵🇼 🇵🇾 🇶🇦 🇷🇪 🇷🇴 🇷🇸 🇷🇺 🇷🇼 🇸🇦 🇸🇧 '
      '🇸🇨 🇸🇩 🇸🇪 🇸🇬 🇸🇭 🇸🇮 🇸🇯 🇸🇰 🇸🇱 🇸🇲 🇸🇳 🇸🇴 🇸🇷 🇸🇸 🇸🇹 🇸🇻 '
      '🇸🇽 🇸🇾 🇸🇿 🇹🇦 🇹🇨 🇹🇩 🇹🇫 🇹🇬 🇹🇭 🇹🇯 🇹🇰 🇹🇱 🇹🇲 🇹🇳 🇹🇴 🇹🇷 '
      '🇹🇹 🇹🇻 🇹🇼 🇹🇿 🇺🇦 🇺🇬 🇺🇲 🇺🇳 🇺🇸 🇺🇾 🇺🇿 🇻🇦 🇻🇨 🇻🇪 🇻🇬 🇻🇮 '
      '🇻🇳 🇻🇺 🇼🇫 🇼🇸 🇽🇰 🇾🇪 🇾🇹 🇿🇦 🇿🇲 🇿🇼 🏴󠁧󠁢󠁥󠁮󠁧󠁿 🏴󠁧󠁢󠁳󠁣󠁴󠁿 🏴󠁧󠁢󠁷󠁬󠁳󠁿',
};

/// Je Sprache eine Zeile pro Emoji in derselben Reihenfolge: Name|weitere Suchwörter.
const emojiNames = <String, String>{
  'en': r'''
grinning face|cheerful cheery grin happy laugh nice smile smiling teeth
grinning face with big eyes|awesome grin happy mouth open smile smiling teeth yay
grinning face with smiling eyes|eye grin happy laugh lol mouth open smile
beaming face with smiling eyes|eye grin grinning happy nice smile teeth
grinning squinting face|closed eyes haha hahaha happy laugh lol mouth open rofl smile smiling
grinning face with sweat|cold dejected excited mouth nervous open smile smiling stress stressed
rolling on the floor laughing|crying face funny haha happy hehe hilarious joy laugh lmao lol rofl roflmao tear
face with tears of joy|crying feels funny haha happy hehe hilarious laugh lmao lol rofl roflmao tear
slightly smiling face|happy smile
upside-down face|hehe smile
melting face|disappear dissolve embarrassed haha heat hot liquid lol melt sarcasm sarcastic
winking face|flirt heartbreaker sexy slide tease wink winks
smiling face with smiling eyes|blush eye glad satisfied smile
smiling face with halo|angel angelic angels blessed fairy fairytale fantasy happy innocent peaceful smile spirit tale
smiling face with hearts|3 adore crush heart ily love romance smile you
smiling face with heart-eyes|143 bae eye feels hearts ily kisses love romance romantic smile xoxo
star-struck|excited eyes face grinning smile star starry-eyed wow
face blowing a kiss|adorbs bae flirt heart ily love lover miss muah romantic smooch xoxo you
kissing face|143 date dating flirt ily kiss love smooch smooches xoxo you
smiling face|happy outlined relaxed smile
kissing face with closed eyes|143 bae blush date dating eye flirt ily kisses smooches xoxo
kissing face with smiling eyes|143 closed date dating eye flirt ily kiss kisses love night smile
smiling face with tear|glad grateful happy joy pain proud relieved smile smiley touched
face savoring food|delicious eat full hungry savor smile smiling tasty um yum yummy
face with tongue|awesome cool nice party stuck-out sweet
winking face with tongue|crazy epic eye funny joke loopy nutty party stuck-out wacky weirdo wink yolo
zany face|crazy eye eyes goofy large small
squinting face with tongue|closed eye eyes gross horrible omg stuck-out taste whatever yolo
money-mouth face|money mouth paid
smiling face with open hands|hug hugging
face with hand over mouth|giggle giggling oops realization secret shock sudden surprise whoops
face with open eyes and hand over mouth|amazement awe disbelief embarrass gasp omg quiet scared shock surprise
face with peeking eye|captivated embarrass hide hiding peek peep scared shy stare
shushing face|quiet shh shush
thinking face|chin consider hmm ponder pondering wondering
saluting face|good luck ma’am OK respect salute sir troops yes
zipper-mouth face|keep mouth quiet secret shut zip zipper
face with raised eyebrow|disapproval disbelief distrust emoji hmm mild skeptic skeptical skepticism surprise what
neutral face|awkward blank deadpan expressionless fine jealous meh oh shade straight unamused unhappy unimpressed whatever
expressionless face|awkward dead fine inexpressive jealous meh not oh omg straight uh unhappy unimpressed whatever
face without mouth|awkward blank expressionless mouthless mute quiet secret silence silent speechless
dotted line face|depressed disappear hidden hide introvert invisible meh whatever wtv
face in clouds|absentminded fog head
smirking face|boss dapper flirt homie kidding leer shade slick sly smirk smug snicker suave suspicious swag
unamused face|... bored fine jealous jel jelly pissed smh ugh uhh unhappy weird whatever
face with rolling eyes|eyeroll shade ugh whatever
grimacing face|awk awkward dentist grimace grinning smile smiling
face exhaling|blow blowing exhale exhausted gasp groan relief sigh smiley smoke whisper whistle
lying face|liar lie pinocchio
shaking face|crazy daze earthquake omg panic shock surprise vibrate whoa wow
head shaking horizontally|no shake
head shaking vertically|nod yes
relieved face|calm peace relief zen
pensive face|awful bored dejected died disappointed losing lost sad sucks
sleepy face|crying good night sad sleep sleeping tired
drooling face|
sleeping face|bed bedtime good goodnight nap night sleep tired whatever yawn zzz
face with medical mask|cold dentist dermatologist doctor dr germs medicine sick
face with thermometer|ill sick
face with head-bandage|bandage hurt injury ouch
nauseated face|gross nasty sick vomit
face vomiting|barf ew gross puke sick spew throw up vomit
sneezing face|fever flu gesundheit sick sneeze
hot face|dying feverish heat panting red-faced stroke sweating tongue
cold face|blue blue-faced freezing frostbite icicles subzero teeth
woozy face|dizzy drunk eyes intoxicated mouth tipsy uneven wavy
face with crossed-out eyes|dead dizzy feels knocked out sick tired
face with spiral eyes|confused dizzy hypnotized omg smiley trouble whoa woah woozy
exploding head|blown explode mind mindblown no shocked way
cowboy hat face|cowgirl
partying face|bday birthday celebrate celebration excited happy hat hooray horn party
disguised face|disguise eyebrow glasses incognito moustache mustache nose person spy tache tash
smiling face with sunglasses|awesome beach bright bro chilling cool rad relaxed shades slay smile style swag win
nerd face|brainy clever expert geek gifted glasses intelligent smart
face with monocle|classy fancy rich stuffy wealthy
confused face|befuddled confusing dunno frown hm meh not sad sorry sure
face with diagonal mouth|confused confusion disappointed doubt doubtful frustrated frustration meh skeptical unsure whatever wtv
worried face|anxious butterflies nerves nervous sad stress stressed surprised worry
slightly frowning face|frown sad
frowning face|frown sad
face with open mouth|believe forgot omg shocked surprised sympathy unbelievable unreal whoa wow you
hushed face|epic omg stunned surprised whoa woah
astonished face|cost no omg shocked totally way
flushed face|amazed awkward crazy dazed dead disbelief embarrassed geez heat hot impressed jeez what wow
pleading face|begging big eyes mercy not please pretty puppy sad why
face holding back tears|admiration aww cry embarrassed feelings grateful gratitude joy please proud resist sad
frowning face with open mouth|caught frown guard scared scary surprise what wow
anguished face|forgot scared scary stressed surprise unhappy what wow
fearful face|afraid anxious blame fear scared worried
anxious face with sweat|blue cold eek mouth nervous open rushed scared yikes
sad but relieved face|anxious call close complicated disappointed not sweat time whew
crying face|awful cry feels miss sad tear triste unhappy
loudly crying face|bawling cry sad sob tear tears unhappy
face screaming in fear|epic fearful munch scared scream screamer shocked surprised woah
confounded face|annoyed confused cringe distraught feels frustrated mad sad
persevering face|concentrate concentration focus headache persevere
disappointed face|awful blame dejected fail losing sad unhappy
downcast face with sweat|close cold feels headache nervous sad scared yikes
weary face|crying fail feels hungry mad nooo sad sleepy tired unhappy
tired face|cost feels nap sad sneeze
yawning face|bedtime bored goodnight nap night sleep sleepy tired whatever yawn zzz
face with steam from nose|anger angry feels fume fuming furious fury mad triumph unhappy won
enraged face|anger angry feels mad maddening pouting rage red shade unhappy upset
angry face|anger blame feels frustrated mad maddening rage shade unhappy upset
face with symbols on mouth|censor cursing cussing mad pissed swearing
smiling face with horns|demon devil evil fairy fairytale fantasy purple shade smile tale
angry face with horns|demon devil evil fairy fairytale fantasy imp mischievous purple shade tale
skull|body dead death face fairy fairytale i’m lmao monster tale yolo
skull and crossbones|bone dead death face monster
pile of poo|bs comic doo dung face fml monster poop smelly smh stink stinks stinky turd
clown face|
ogre|creature devil face fairy fairytale fantasy mask monster scary tale
goblin|angry creature face fairy fairytale fantasy mask mean monster tale
ghost|boo creature excited face fairy fairytale fantasy halloween haunting monster scary silly tale
alien|creature extraterrestrial face fairy fairytale fantasy monster space tale ufo
alien monster|creature extraterrestrial face fairy fairytale fantasy game gamer games pixelated space tale ufo
robot|face monster
grinning cat|animal face mouth open smile smiling
grinning cat with smiling eyes|animal eye face grin smile
cat with tears of joy|animal face laugh laughing lol tear
smiling cat with heart-eyes|animal eye face heart love smile
cat with wry smile|animal face ironic
kissing cat|animal closed eye eyes face kiss
weary cat|animal face oh surprised
crying cat|animal cry face sad tear
pouting cat|animal face
see-no-evil monkey|embarrassed evil face forbidden forgot gesture hide no omg prohibited scared secret smh watch
hear-no-evil monkey|animal ears evil face forbidden gesture hear listen no not prohibited secret shh tmi
speak-no-evil monkey|animal evil face forbidden gesture no not oops prohibited quiet secret speak stealth
love letter|heart mail romance valentine
heart with arrow|143 adorbs cupid date emotion ily love romance valentine
heart with ribbon|143 anniversary emotion ily kisses valentine xoxo
sparkling heart|143 emotion excited good ily kisses morning night sparkle xoxo
growing heart|143 emotion excited heartpulse ily kisses muah nervous pulse xoxo
beating heart|143 cardio emotion heartbeat ily love pulsating pulse
revolving hearts|143 adorbs anniversary emotion heart
two hearts|143 anniversary date dating emotion heart ily kisses love loving xoxo
heart decoration|143 emotion hearth purple white
heart exclamation|heavy mark punctuation
broken heart|break crushed emotion heartbroken lonely sad
heart on fire|burn love lust sacred
mending heart|healthier improving recovering recuperating well
red heart|emotion love
pink heart|143 adorable cute emotion ily like love special sweet
orange heart|143
yellow heart|143 cardiac emotion ily love
green heart|143 emotion ily love romantic
blue heart|143 emotion ily love romance
light blue heart|143 cute cyan emotion ily like love sky special teal
purple heart|143 bestest emotion ily love
brown heart|143
black heart|evil wicked
grey heart|143 emotion gray ily love silver slate special
white heart|143
kiss mark|dating emotion heart kissing lips romance sexy
hundred points|100 a+ agree clearly definitely faithful fleek full keep perfect point score TRUE truth yup
anger symbol|angry comic mad upset
collision|bomb boom collide comic explode
dizzy|comic shining shooting star stars
sweat droplets|comic drip droplet drops splashing squirt water wet work workout
dashing away|cloud comic dash fart fast go gone gotta running smoke
hole|
speech balloon|bubble comic dialog message sms talk text typing
eye in speech bubble|balloon witness
left speech bubble|balloon dialog
right anger bubble|angry balloon mad
thought balloon|bubble cartoon cloud comic daydream decisions dream idea invent invention realize think thoughts wonder
ZZZ|comic good goodnight night sleep sleeping sleepy tired
waving hand|bye cya g2g greetings gtg hello hey hi later outtie ttfn ttyl wave yo you
raised back of hand|backhand
hand with fingers splayed|finger raised stop
raised hand|5 five high stop
vulcan salute|finger hand hands
rightwards hand|handshake hold reach right rightward shake
leftwards hand|handshake hold left leftward reach shake
palm down hand|dismiss drop dropped pick shoo up
palm up hand|beckon catch come hold know lift me offer tell
leftwards pushing hand|block five halt high hold leftward pause push refuse slap stop wait
rightwards pushing hand|block five halt high hold pause push refuse rightward slap stop wait
OK hand|awesome bet dope fleek fosho got gotcha legit okay pinch rad sure sweet three
pinched fingers|gesture hand hold huh interrogation patience relax sarcastic ugh what zip
pinching hand|amount bit fingers little small sort
victory hand|peace v
crossed fingers|cross finger hand luck
hand with index finger and thumb crossed|<3 expensive heart love money snap
love-you gesture|fingers hand ILY love three you
sign of the horns|finger hand rock-on
call me hand|hang loose Shaka
backhand index pointing left|finger hand point
backhand index pointing right|finger hand point
backhand index pointing up|finger hand point
middle finger|hand
backhand index pointing down|finger hand point
index pointing up|finger hand point this
index pointing at the viewer|finger hand poke you
thumbs up|+1 good hand like thumb yes
thumbs down|-1 bad dislike good hand no nope thumb
raised fist|clenched hand punch solidarity
oncoming fist|absolutely agree boom bro bruh bump clenched correct hand knuckle pound punch rock ttyl
left-facing fist|leftwards
right-facing fist|rightwards
clapping hands|applause approval awesome clap congrats congratulations excited good great hand homie job nice prayed well yay
raising hands|celebration gesture hand hooray praise raised
heart hands|<3 love you
open hands|hand hug jazz swerve
palms up together|cupped dua hands pray prayer wish
handshake|agreement deal hand meeting shake
folded hands|appreciate ask beg blessed bow cmon five gesture hand high please pray thanks thx
writing hand|write
nail polish|bored care cosmetics done makeup manicure whatever
selfie|camera phone
flexed biceps|arm beast bench bodybuilder bro curls flex gains gym jacked muscle press ripped strong weightlift
mechanical arm|accessibility prosthetic
mechanical leg|accessibility prosthetic
leg|bent foot kick knee limb
foot|ankle feet kick stomp
ear|body ears hear hearing listen listening sound
ear with hearing aid|accessibility hard
nose|body noses nosey odor smell smells
brain|intelligent smart
anatomical heart|beat cardiology heartbeat organ pulse real red
lungs|breath breathe exhalation inhalation lung organ respiration
tooth|dentist pearly teeth white
bone|bones dog skeleton wishbone
eyes|body eye face googly look looking omg peep see seeing
eye|1 body one
tongue|body lick slurp
mouth|beauty body kiss kissing lips lipstick
biting lip|anxious bite fear flirt flirting kiss lipstick nervous sexy uncomfortable worried worry
baby|babies children goo infant newborn pregnant young
child|bright-eyed grandchild kid young younger
boy|bright-eyed child grandson kid son young younger
girl|bright-eyed child daughter granddaughter kid Virgo young younger zodiac
person|adult
person: blond hair|blond-haired human
man|adult bro
person: beard|bearded whiskers
man: beard|bearded whiskers
woman: beard|bearded whiskers
man: red hair|adult bro
man: curly hair|adult bro
man: white hair|adult bro
man: bald|adult bro
woman|adult lady
woman: red hair|adult lady
person: red hair|adult
woman: curly hair|adult lady
person: curly hair|adult
woman: white hair|adult lady
person: white hair|adult
woman: bald|adult lady
person: bald|adult
woman: blond hair|blond-haired blonde
man: blond hair|blond-haired
older person|adult elderly grandparent old wise
old man|adult bald elderly gramps grandfather grandpa wise
old woman|adult elderly grandma grandmother granny lady wise
person frowning|annoyed disappointed disgruntled disturbed frown frustrated gesture irritated upset
man frowning|annoyed disappointed disgruntled disturbed frown frustrated gesture irritated upset
woman frowning|annoyed disappointed disgruntled disturbed frown frustrated gesture irritated upset
person pouting|disappointed downtrodden frown grimace scowl sulk upset whine
man pouting|disappointed downtrodden frown grimace scowl sulk upset whine
woman pouting|disappointed downtrodden frown grimace scowl sulk upset whine
person gesturing NO|forbidden gesture hand not prohibit
man gesturing NO|forbidden gesture hand not prohibit
woman gesturing NO|forbidden gesture hand not prohibit
person gesturing OK|exercise gesture hand omg
man gesturing OK|exercise gesture hand omg
woman gesturing OK|exercise gesture hand omg
person tipping hand|fetch flick flip gossip sarcasm sarcastic sassy seriously whatever
man tipping hand|fetch flick flip gossip sarcasm sarcastic sassy seriously whatever
woman tipping hand|fetch flick flip gossip sarcasm sarcastic sassy seriously whatever
person raising hand|gesture here know me pick question raise
man raising hand|gesture here know me pick question raise
woman raising hand|gesture here know me pick question raise
deaf person|accessibility ear gesture hear
deaf man|accessibility ear gesture hear
deaf woman|accessibility ear gesture hear
person bowing|apology ask beg bow favor forgive gesture meditate meditation pity regret sorry
man bowing|apology ask beg bow favor forgive gesture meditate meditation pity regret sorry
woman bowing|apology ask beg bow favor forgive gesture meditate meditation pity regret sorry
person facepalming|again bewilder disbelief exasperation facepalm no not oh omg shock smh
man facepalming|again bewilder disbelief exasperation facepalm no not oh omg shock smh
woman facepalming|again bewilder disbelief exasperation facepalm no not oh omg shock smh
person shrugging|doubt dunno guess idk ignorance indifference knows maybe shrug whatever who
man shrugging|doubt dunno guess idk ignorance indifference knows maybe shrug whatever who
woman shrugging|doubt dunno guess idk ignorance indifference knows maybe shrug whatever who
health worker|doctor healthcare nurse therapist
man health worker|doctor healthcare nurse therapist
woman health worker|doctor healthcare nurse therapist
student|graduate
man student|graduate
woman student|graduate
teacher|instructor lecturer professor
man teacher|instructor lecturer professor
woman teacher|instructor lecturer professor
judge|justice law scales
man judge|justice law scales
woman judge|justice law scales
farmer|gardener rancher
man farmer|gardener rancher
woman farmer|gardener rancher
cook|chef
man cook|chef
woman cook|chef
mechanic|electrician plumber tradesperson
man mechanic|electrician plumber tradesperson
woman mechanic|electrician plumber tradesperson
factory worker|assembly industrial
man factory worker|assembly industrial
woman factory worker|assembly industrial
office worker|architect business manager white-collar
man office worker|architect business manager white-collar
woman office worker|architect business manager white-collar
scientist|biologist chemist engineer mathematician physicist
man scientist|biologist chemist engineer mathematician physicist
woman scientist|biologist chemist engineer mathematician physicist
technologist|coder computer developer inventor software
man technologist|coder computer developer inventor software
woman technologist|coder computer developer inventor software
singer|actor entertainer rock rockstar star
man singer|actor entertainer rock rockstar star
woman singer|actor entertainer rock rockstar star
artist|palette
man artist|palette
woman artist|palette
pilot|plane
man pilot|plane
woman pilot|plane
astronaut|rocket space
man astronaut|rocket space
woman astronaut|rocket space
firefighter|fire firetruck
man firefighter|fire firetruck
woman firefighter|fire firetruck
police officer|apprehend arrest citation cop law over pulled undercover
man police officer|apprehend arrest citation cop law over pulled undercover
woman police officer|apprehend arrest citation cop law over pulled undercover
detective|sleuth spy
man detective|sleuth spy
woman detective|sleuth spy
guard|buckingham helmet london palace
man guard|buckingham helmet london palace
woman guard|buckingham helmet london palace
ninja|assassin fight fighter hidden person secret skills sly soldier stealth war
construction worker|build fix hardhat hat man person rebuild remodel repair work
man construction worker|build fix hardhat hat rebuild remodel repair work
woman construction worker|build fix hardhat hat man rebuild remodel repair work
person with crown|monarch noble regal royal royalty
prince|crown fairy fairytale fantasy king royal royalty tale
princess|crown fairy fairytale fantasy queen royal royalty tale
person wearing turban|
man wearing turban|
woman wearing turban|
person with skullcap|cap Chinese gua guapi hat mao pi
woman with headscarf|bandana head hijab kerchief mantilla tichel
person in tuxedo|formal wedding
man in tuxedo|formal groom wedding
woman in tuxedo|formal wedding
person with veil|wedding
man with veil|wedding
woman with veil|bride wedding
pregnant woman|
pregnant man|belly bloated full overeat
pregnant person|belly bloated full overeat stuffed
breast-feeding|baby breast feeding mom mother nursing woman
woman feeding baby|feed mom mother nanny newborn nursing
man feeding baby|dad father feed nanny newborn nursing
person feeding baby|feed nanny newborn nursing parent
baby angel|church face fairy fairytale fantasy tale
Santa Claus|celebration Christmas fairy fantasy father holiday merry tale xmas
Mrs. Claus|celebration Christmas fairy fantasy holiday merry mother Mrs santa tale xmas
Mx Claus|celebration Christmas fairy fantasy holiday merry santa tale xmas
superhero|good hero superpower
man superhero|good hero superpower
woman superhero|good hero heroine superpower
supervillain|bad criminal evil superpower villain
man supervillain|bad criminal evil superpower villain
woman supervillain|bad criminal evil superpower villain
mage|fantasy magic play sorcerer sorceress sorcery spell summon witch wizard
man mage|fantasy magic play sorcerer sorceress sorcery spell summon witch wizard
woman mage|fantasy magic play sorcerer sorceress sorcery spell summon witch wizard
fairy|fairytale fantasy myth person pixie tale wings
man fairy|fairytale fantasy myth Oberon person pixie Puck tale wings
woman fairy|fairytale fantasy myth person pixie tale Titania wings
vampire|blood Dracula fangs halloween scary supernatural teeth undead
man vampire|blood fangs halloween scary supernatural teeth undead
woman vampire|blood fangs halloween scary supernatural teeth undead
merperson|creature fairytale folklore ocean sea siren trident
merman|creature fairytale folklore Neptune ocean Poseidon sea siren trident Triton
mermaid|creature fairytale folklore merwoman ocean sea siren trident
elf|elves enchantment fantasy folklore magic magical myth
man elf|elves enchantment fantasy folklore magic magical myth
woman elf|elves enchantment fantasy folklore magic magical myth
genie|djinn fantasy jinn lamp myth rub wishes
man genie|djinn fantasy jinn lamp myth rub wishes
woman genie|djinn fantasy jinn lamp myth rub wishes
zombie|apocalypse dead halloween horror scary undead walking
man zombie|apocalypse dead halloween horror scary undead walking
woman zombie|apocalypse dead halloween horror scary undead walking
troll|fairy fantasy monster tale trolling
person getting massage|face headache relax relaxing salon soothe spa tension therapy treatment
man getting massage|face headache relax relaxing salon soothe spa tension therapy treatment
woman getting massage|face headache relax relaxing salon soothe spa tension therapy treatment
person getting haircut|barber beauty chop cosmetology cut groom hair parlor shears style
man getting haircut|barber beauty chop cosmetology cut groom hair parlor person shears style
woman getting haircut|barber beauty chop cosmetology cut groom hair parlor person shears style
person walking|amble gait hike man pace pedestrian stride stroll walk
man walking|amble gait hike pace pedestrian stride stroll walk
woman walking|amble gait hike man pace pedestrian stride stroll walk
person walking: facing right|amble gait hike man pace pedestrian stride stroll walk
woman walking: facing right|amble gait hike man pace pedestrian stride stroll walk
man walking: facing right|amble gait hike pace pedestrian stride stroll walk
person standing|stand
man standing|stand
woman standing|stand
person kneeling|kneel knees
man kneeling|kneel knees
woman kneeling|kneel knees
person kneeling: facing right|kneel knees
woman kneeling: facing right|kneel knees
man kneeling: facing right|kneel knees
person with white cane|accessibility blind probing
person with white cane: facing right|accessibility blind probing
man with white cane|accessibility blind probing
man with white cane: facing right|accessibility blind probing
woman with white cane|accessibility blind probing
woman with white cane: facing right|accessibility blind probing
person in motorized wheelchair|accessibility
person in motorized wheelchair: facing right|accessibility
man in motorized wheelchair|accessibility
man in motorized wheelchair: facing right|accessibility
woman in motorized wheelchair|accessibility
woman in motorized wheelchair: facing right|accessibility
person in manual wheelchair|accessibility
person in manual wheelchair: facing right|accessibility
man in manual wheelchair|accessibility
man in manual wheelchair: facing right|accessibility
woman in manual wheelchair|accessibility
woman in manual wheelchair: facing right|accessibility
person running|fast hurry marathon move quick race racing run rush speed
man running|fast hurry marathon move quick race racing run rush speed
woman running|fast hurry marathon move quick race racing run rush speed
person running: facing right|fast hurry marathon move quick race racing run rush speed
woman running: facing right|fast hurry marathon move quick race racing run rush speed
man running: facing right|fast hurry marathon move quick race racing run rush speed
woman dancing|dance dancer elegant festive flair flamenco groove let’s salsa tango
man dancing|dance dancer elegant festive flair flamenco groove let’s salsa tango
person in suit levitating|business
people with bunny ears|bestie bff counterpart dancer double ear identical pair party partying soulmate twin twinsies
men with bunny ears|bestie bff counterpart dancer double ear identical pair party partying people soulmate twin twinsies
women with bunny ears|bestie bff counterpart dancer double ear identical pair party partying people soulmate twin twinsies
person in steamy room|day luxurious pamper relax sauna spa steam steambath unwind
man in steamy room|day luxurious pamper relax sauna spa steam steambath unwind
woman in steamy room|day luxurious pamper relax sauna spa steam steambath unwind
person climbing|climb climber mountain rock scale up
man climbing|climb climber mountain rock scale up
woman climbing|climb climber mountain rock scale up
person fencing|fencer sword
horse racing|jockey racehorse riding sport
skier|ski snow
snowboarder|ski snow snowboard sport
person golfing|ball birdie caddy driving golf green pga putt range tee
man golfing|ball birdie caddy driving golf green pga putt range tee
woman golfing|ball birdie caddy driving golf green pga putt range tee
person surfing|beach ocean sport surf surfer swell waves
man surfing|beach ocean sport surf surfer swell waves
woman surfing|beach ocean person sport surf surfer swell waves
person rowing boat|canoe cruise fishing lake oar paddle raft river row rowboat
man rowing boat|canoe cruise fishing lake oar paddle raft river row rowboat
woman rowing boat|canoe cruise fishing lake oar paddle raft river row rowboat
person swimming|freestyle sport swim swimmer triathlon
man swimming|freestyle sport swim swimmer triathlon
woman swimming|freestyle man sport swim swimmer triathlon
person bouncing ball|athletic basketball championship dribble net player throw
man bouncing ball|athletic basketball championship dribble net player throw
woman bouncing ball|athletic basketball championship dribble net player throw
person lifting weights|barbell bodybuilder deadlift lifter powerlifting weight weightlifter workout
man lifting weights|barbell bodybuilder deadlift lifter powerlifting weight weightlifter workout
woman lifting weights|barbell bodybuilder deadlift lifter powerlifting weight weightlifter workout
person biking|bicycle bicyclist bike cycle cyclist riding sport
man biking|bicycle bicyclist bike cycle cyclist riding sport
woman biking|bicycle bicyclist bike cycle cyclist riding sport
person mountain biking|bicycle bicyclist bike cycle cyclist riding sport
man mountain biking|bicycle bicyclist bike cycle cyclist riding sport
woman mountain biking|bicycle bicyclist bike cycle cyclist riding sport
person cartwheeling|active cartwheel excited flip gymnastics happy somersault
man cartwheeling|active cartwheel excited flip gymnastics happy somersault
woman cartwheeling|active cartwheel excited flip gymnastics happy somersault
people wrestling|combat duel grapple ring tournament wrestle
men wrestling|combat duel grapple ring tournament wrestle
women wrestling|combat duel grapple ring tournament wrestle
person playing water polo|sport swimming waterpolo
man playing water polo|sport swimming waterpolo
woman playing water polo|sport swimming waterpolo
person playing handball|athletics ball catch chuck hurl lob pitch sport throw toss
man playing handball|athletics ball catch chuck hurl lob pitch sport throw toss
woman playing handball|athletics ball catch chuck hurl lob pitch sport throw toss
person juggling|act balance balancing handle juggle manage multitask skill
man juggling|act balance balancing handle juggle manage multitask skill
woman juggling|act balance balancing handle juggle manage multitask skill
person in lotus position|cross legged legs meditation peace relax serenity yoga yogi zen
man in lotus position|cross legged legs meditation peace relax serenity yoga yogi zen
woman in lotus position|cross legged legs meditation peace relax serenity yoga yogi zen
person taking bath|bathtub tub
person in bed|bedtime good goodnight hotel nap night sleep tired zzz
people holding hands|bae bestie bff couple dating flirt friends hand hold twins
women holding hands|bae bestie bff couple dating flirt friends girls hand hold sisters twins
woman and man holding hands|bae bestie bff couple dating flirt friends hand hold twins
men holding hands|bae bestie bff boys brothers couple dating flirt friends hand hold twins
kiss|anniversary babe bae couple date dating heart love mwah person romance together xoxo
kiss: woman, man|anniversary babe bae couple date dating heart love mwah person romance together xoxo
kiss: man, man|anniversary babe bae couple date dating heart love mwah person romance together xoxo
kiss: woman, woman|anniversary babe bae couple date dating heart love mwah person romance together xoxo
couple with heart|anniversary babe bae dating kiss love person relationship romance together you
couple with heart: woman, man|anniversary babe bae dating kiss love person relationship romance together you
couple with heart: man, man|anniversary babe bae dating kiss love person relationship romance together you
couple with heart: woman, woman|anniversary babe bae dating kiss love person relationship romance together you
family: man, woman, boy|child
family: man, woman, girl|child
family: man, woman, girl, boy|child
family: man, woman, boy, boy|child
family: man, woman, girl, girl|child
family: man, man, boy|child
family: man, man, girl|child
family: man, man, girl, boy|child
family: man, man, boy, boy|child
family: man, man, girl, girl|child
family: woman, woman, boy|child
family: woman, woman, girl|child
family: woman, woman, girl, boy|child
family: woman, woman, boy, boy|child
family: woman, woman, girl, girl|child
family: man, boy|child
family: man, boy, boy|child
family: man, girl|child
family: man, girl, boy|child
family: man, girl, girl|child
family: woman, boy|child
family: woman, boy, boy|child
family: woman, girl|child
family: woman, girl, boy|child
family: woman, girl, girl|child
speaking head|face silhouette speak
bust in silhouette|mysterious shadow
busts in silhouette|bff bust everyone friend friends people
people hugging|comfort embrace farewell friendship goodbye hello hug love thanks
family|child
family: adult, adult, child|
family: adult, adult, child, child|
family: adult, child|
family: adult, child, child|
footprints|barefoot clothing footprint omw print walk
monkey face|animal banana
monkey|animal banana
gorilla|animal
orangutan|animal ape monkey
dog face|adorbs animal pet puppies puppy
dog|animal animals dogs pet
guide dog|accessibility animal blind
service dog|accessibility animal assistance
poodle|animal dog fluffy
wolf|animal face
fox|animal face
raccoon|animal curious sly
cat face|animal kitten kitty pet
cat|animal animals cats kitten pet
black cat|animal feline halloween meow unlucky
lion|alpha animal face Leo mane order rawr roar safari strong zodiac
tiger face|animal big cat predator
tiger|animal big cat predator zoo
leopard|animal big cat predator zoo
horse face|animal dressage equine farm horses
moose|alces animal antlers elk mammal
donkey|animal ass burro hinny mammal mule stubborn
horse|animal equestrian farm racehorse racing
unicorn|face
zebra|animal stripe
deer|animal
bison|animal buffalo herd wisent
cow face|animal farm milk moo
ox|animal animals bull farm Taurus zodiac
water buffalo|animal zoo
cow|animal animals farm milk moo
pig face|animal bacon farm pork
pig|animal bacon farm pork sow
boar|animal pig
pig nose|animal face farm smell snout
ram|animal Aries horns male sheep zodiac zoo
ewe|animal baa farm female fluffy lamb sheep wool
goat|animal Capricorn farm milk zodiac
camel|animal desert dromedary hump one
two-hump camel|animal bactrian desert hump two
llama|alpaca animal guanaco vicuña wool
giraffe|animal spots
elephant|animal
mammoth|animal extinction large tusk wooly
rhinoceros|animal
hippopotamus|animal hippo
mouse face|animal
mouse|animal animals
rat|animal
hamster|animal face pet
rabbit face|animal bunny pet
rabbit|animal bunny pet
chipmunk|animal squirrel
beaver|animal dam teeth
hedgehog|animal spiny
bat|animal vampire
bear|animal face grizzly growl honey
polar bear|animal arctic white
koala|animal australia bear down face marsupial under
panda|animal bamboo face
sloth|lazy slow
otter|animal fishing playful
skunk|animal stink
kangaroo|animal joey jump marsupial
badger|animal honey pester
paw prints|feet paws print
turkey|bird gobble thanksgiving
chicken|animal bird ornithology
rooster|animal bird ornithology
hatching chick|animal baby bird egg
baby chick|animal bird ornithology
front-facing baby chick|animal bird newborn ornithology
bird|animal ornithology
penguin|animal antarctica bird ornithology
dove|bird fly ornithology peace
eagle|animal bird ornithology
duck|animal bird ornithology
swan|animal bird cygnet duckling ornithology ugly
owl|animal bird ornithology wise
dodo|animal bird extinction large ornithology
feather|bird flight light plumage
flamingo|animal bird flamboyant ornithology tropical
peacock|animal bird colorful ornithology ostentatious peahen pretty proud
parrot|animal bird ornithology pirate talk
wing|angelic ascend aviation bird fly flying heavenly mythology soar
black bird|animal beak caw corvid crow ornithology raven rook
goose|animal bird duck flock fowl gaggle gander geese honk ornithology silly
phoenix|ascend ascension emerge fantasy firebird glory immortal rebirth reincarnation reinvent renewal revival revive rise transform
frog|animal face
crocodile|animal zoo
turtle|animal terrapin tortoise
lizard|animal reptile
snake|animal bearer Ophiuchus serpent zodiac
dragon face|animal fairy fairytale tale
dragon|animal fairy fairytale knights tale
sauropod|brachiosaurus brontosaurus dinosaur diplodocus
T-Rex|dinosaur Rex T Tyrannosaurus
spouting whale|animal beach face ocean
whale|animal beach ocean
dolphin|animal beach flipper ocean
seal|animal lion ocean sea
fish|animal dinner fishes fishing Pisces zodiac
tropical fish|animal fishes
blowfish|animal fish
shark|animal fish
octopus|animal creature ocean
spiral shell|animal beach conch sea
coral|change climate ocean reef sea
jellyfish|animal aquarium burn invertebrate jelly life marine ocean ouch plankton sea sting stinger tentacles
snail|animal escargot garden nature slug
butterfly|insect pretty
bug|animal garden insect
ant|animal garden insect
honeybee|animal bee bumblebee honey insect nature spring
beetle|animal bug insect
lady beetle|animal garden insect ladybird ladybug nature
cricket|animal bug grasshopper insect Orthoptera
cockroach|animal insect pest roach
spider|animal insect
spider web|
scorpion|Scorpio Scorpius zodiac
mosquito|bite disease fever insect malaria pest virus
fly|animal disease insect maggot pest rotting
worm|animal annelid earthworm parasite
microbe|amoeba bacteria science virus
bouquet|anniversary birthday date flower love plant romance
cherry blossom|flower plant spring springtime
white flower|
lotus|beauty Buddhism calm flower Hinduism peace purity serenity
rosette|plant
rose|beauty elegant flower love plant red valentine
wilted flower|dying
hibiscus|flower plant
sunflower|flower outdoors plant sun
blossom|buttercup dandelion flower plant
tulip|blossom flower growth plant
hyacinth|bloom bluebonnet flower indigo lavender lilac lupine plant purple shrub snapdragon spring violet
seedling|plant sapling sprout young
potted plant|decor grow house nurturing pot
evergreen tree|christmas forest pine
deciduous tree|forest green habitat shedding
palm tree|beach plant tropical
cactus|desert drought nature plant
sheaf of rice|ear grain grains plant
herb|leaf plant
shamrock|irish plant
four leaf clover|4 four-leaf irish lucky plant
maple leaf|falling
fallen leaf|autumn fall falling
leaf fluttering in wind|blow flutter
empty nest|branch home nesting
nest with eggs|bird branch egg nesting
mushroom|fungus toadstool
grapes|Dionysus fruit grape
melon|cantaloupe fruit
watermelon|fruit
tangerine|c citrus fruit nectarine orange vitamin
lemon|citrus fruit sour
lime|acidity citrus cocktail fruit garnish key margarita mojito refreshing salsa sour tangy tequila tropical zest
banana|fruit potassium
pineapple|colada fruit pina tropical
mango|food fruit tropical
red apple|diet food fruit health ripe
green apple|fruit
pear|fruit
peach|fruit
cherries|berries cherry fruit red
strawberry|berry fruit
blueberries|berries berry bilberry blue blueberry food fruit
kiwi fruit|food
tomato|food fruit vegetable
olive|food
coconut|colada palm piña
avocado|food fruit
eggplant|aubergine vegetable
potato|food vegetable
carrot|food vegetable
ear of corn|crops farm maize maze
hot pepper|
bell pepper|capsicum food vegetable
cucumber|food pickle vegetable
leafy green|bok burgers cabbage choy kale lettuce salad
broccoli|cabbage wild
garlic|flavoring
onion|flavoring
peanuts|food nut peanut vegetable
beans|food kidney legume small
chestnut|almond plant
ginger root|beer health herb natural spice
pea pod|beans beanstalk edamame legume soybean vegetable veggie
brown mushroom|food fungi fungus nature pizza portobello shiitake shroom spore sprout toppings truffle vegetable vegetarian veggie
bread|carbs food grain loaf restaurant toast wheat
croissant|bread breakfast crescent food french roll
baguette bread|food french
flatbread|arepa bread food gordita lavash naan pita
pretzel|convoluted twisted
bagel|bakery bread breakfast schmear
pancakes|breakfast crêpe food hotcake pancake
waffle|breakfast indecisive iron
cheese wedge|
meat on bone|
poultry leg|bone chicken drumstick hungry turkey
cut of meat|chop lambchop porkchop red steak
bacon|breakfast food meat
hamburger|burger eat fast food hungry
french fries|fast food
pizza|cheese food hungry pepperoni slice
hot dog|frankfurter hotdog sausage
sandwich|bread
taco|mexican
burrito|mexican wrap
tamale|food mexican pamonha wrapped
stuffed flatbread|falafel food gyro kebab
falafel|chickpea meatball
egg|breakfast food
cooking|breakfast easy egg fry frying over pan restaurant side sunny up
shallow pan of food|casserole paella
pot of food|soup stew
fondue|cheese chocolate food melted pot ski
bowl with spoon|breakfast cereal congee oatmeal porridge
green salad|food
popcorn|corn movie pop
butter|dairy
salt|condiment flavor mad salty shaker taste upset
canned food|can
bento box|food
rice cracker|food
rice ball|food Japanese
cooked rice|food
curry rice|food
steaming bowl|chopsticks food noodle pho ramen soup
spaghetti|food meatballs pasta restaurant
roasted sweet potato|food
oden|food kebab restaurant seafood skewer stick
sushi|food
fried shrimp|prawn tempura
fish cake with swirl|food pastry restaurant
moon cake|autumn festival yuèbǐng
dango|dessert Japanese skewer stick sweet
dumpling|empanada gyōza jiaozi pierogi potsticker
fortune cookie|prophecy
takeout box|chopsticks delivery food oyster pail
crab|Cancer zodiac
lobster|animal bisque claws seafood
shrimp|food shellfish small
squid|animal food mollusk
oyster|diving pearl
soft ice cream|dessert food icecream restaurant serve sweet
shaved ice|dessert restaurant sweet
ice cream|dessert food restaurant sweet
doughnut|breakfast dessert donut food sweet
cookie|chip chocolate dessert sweet
birthday cake|bday celebration dessert happy pastry sweet
shortcake|cake dessert pastry slice sweet
cupcake|bakery dessert sprinkles sugar sweet treat
pie|apple filling fruit meat pastry pumpkin slice
chocolate bar|candy dessert halloween sweet tooth
candy|cavities dessert halloween restaurant sweet tooth wrapper
lollipop|candy dessert food restaurant sweet
custard|dessert pudding sweet
honey pot|barrel bear food honeypot jar sweet
baby bottle|babies birth born drink infant milk newborn
glass of milk|drink
hot beverage|cafe caffeine chai coffee drink morning steaming tea
teapot|brew drink food pot tea
teacup without handle|beverage cup drink oolong tea
sake|bar beverage bottle cup drink restaurant
bottle with popping cork|bar drink
wine glass|alcohol bar beverage booze club drink drinking drinks restaurant
cocktail glass|alcohol bar booze club drink drinking drinks mad martini men
tropical drink|alcohol bar booze club cocktail drinking drinks drunk mai party tai tropics
beer mug|alcohol ale bar booze drink drinking drinks octoberfest oktoberfest pint stein summer
clinking beer mugs|alcohol bar booze bottoms cheers clink drinking drinks
clinking glasses|celebrate clink drink glass
tumbler glass|liquor scotch shot whiskey whisky
pouring liquid|accident drink empty glass oops pour spill water
cup with straw|drink juice malt soda soft water
bubble tea|boba food milk pearl
beverage box|juice straw sweet
mate|drink
ice|cold cube iceberg
chopsticks|hashi jeotgarak kuaizi
fork and knife with plate|cooking dinner eat
fork and knife|breakfast breaky cooking cutlery delicious dinner eat feed food hungry lunch restaurant yum yummy
spoon|eat tableware
kitchen knife|chef cooking hocho tool weapon
jar|condiment container empty nothing sauce store
amphora|Aquarius cooking drink jug tool weapon zodiac
globe showing Europe-Africa|Africa earth Europe world
globe showing Americas|earth world
globe showing Asia-Australia|Asia Australia earth world
globe with meridians|earth internet web world worldwide
world map|
map of Japan|
compass|direction magnetic navigation orienteering
snow-capped mountain|cold snow
mountain|
volcano|eruption mountain nature
mount fuji|mountain nature
camping|
beach with umbrella|
desert|
desert island|
national park|
stadium|
classical building|
building construction|crane
brick|bricks clay mortar wall
rock|boulder heavy solid stone tough
wood|log lumber timber
hut|home house roundhouse shelter yurt
houses|house
derelict house|home
house|building country heart home ranch settle simple suburban suburbia where
house with garden|building country heart home ranch settle simple suburban suburbia where
office building|city cubical job
Japanese post office|building
post office|building European
hospital|building doctor medicine
bank|building
hotel|building
love hotel|building
convenience store|24 building hours
school|building
department store|building
factory|building
Japanese castle|building
castle|building European
wedding|chapel hitched nuptials romance
Tokyo tower|
Statue of Liberty|new ny nyc york
church|bless chapel Christian cross religion
mosque|islam masjid Muslim religion
hindu temple|
synagogue|Jew Jewish judaism religion temple
shinto shrine|religion
kaaba|hajj islam Muslim religion umrah
fountain|
tent|camping
foggy|fog
night with stars|star
cityscape|city
sunrise over mountains|morning sun
sunrise|morning nature sun
cityscape at dusk|building city evening landscape sun sunset
sunset|building dusk sun
bridge at night|
hot springs|hotsprings steaming
carousel horse|entertainment
playground slide|amusement park play playing sliding theme
ferris wheel|amusement park theme
roller coaster|amusement park theme
barber pole|cut fresh haircut shave
circus tent|
locomotive|caboose engine railway steam train trains travel
railway car|electric train tram travel trolleybus
high-speed train|railway shinkansen speed
bullet train|high-speed nose railway shinkansen speed travel
train|arrived choo railway
metro|subway travel
light rail|arrived monorail railway
station|railway train
tram|trolleybus
monorail|vehicle
mountain railway|car trip
tram car|bus trolley trolleybus
bus|school vehicle
oncoming bus|cars
trolleybus|bus tram trolley
minibus|bus drive van vehicle
ambulance|emergency vehicle
fire engine|truck
police car|5–0 cops patrol
oncoming police car|
taxi|cab cabbie car drive vehicle yellow
oncoming taxi|cab cabbie cars drove hail yellow
automobile|car driving vehicle
oncoming automobile|car cars drove vehicle
sport utility vehicle|car drive recreational sportutility
pickup truck|automobile car flatbed pick-up transportation
delivery truck|car drive vehicle
articulated lorry|car drive move semi truck vehicle
tractor|vehicle
racing car|zoom
motorcycle|racing
motor scooter|
manual wheelchair|accessibility
motorized wheelchair|accessibility
auto rickshaw|tuk
bicycle|bike class cycle cycling cyclist gang ride spin spinning
kick scooter|
skateboard|board skate skater wheels
roller skate|blades skates sport
bus stop|busstop
motorway|highway road
railway track|train
oil drum|
fuel pump|diesel fuelpump gas gasoline station
wheel|car circle tire turn vehicle
police car light|alarm alert beacon emergency revolving siren
horizontal traffic light|intersection signal stop stoplight
vertical traffic light|drove intersection signal stop stoplight
stop sign|octagonal
construction|barrier
anchor|ship tool
ring buoy|float life lifesaver preserver rescue safety save saver swim
sailboat|boat resort sailing sea yacht
canoe|boat
speedboat|billionaire boat lake luxury millionaire summer travel
passenger ship|
ferry|boat passenger
motor boat|motorboat
ship|boat passenger travel
airplane|aeroplane fly flying jet plane travel
small airplane|aeroplane plane
airplane departure|aeroplane check-in departures plane
airplane arrival|aeroplane arrivals arriving landing plane
parachute|hang-glide parasail skydive
seat|chair
helicopter|copter roflcopter travel vehicle
suspension railway|
mountain cableway|cable gondola lift ski
aerial tramway|cable car gondola ropeway
satellite|space
rocket|launch rockets space travel
flying saucer|aliens extra terrestrial UFO
bellhop bell|hotel
luggage|bag packing roller suitcase travel
hourglass done|sand time timer
hourglass not done|flowing hours sand timer waiting yolo
watch|clock time
alarm clock|hours hrs late time waiting
stopwatch|clock time
timer clock|
mantelpiece clock|time
twelve o’clock|12 00 clock time
twelve-thirty|12 30 clock thirty time twelve
one o’clock|1 00 clock time
one-thirty|1 30 clock one thirty time
two o’clock|2 00 clock time
two-thirty|2 30 clock thirty time two
three o’clock|3 00 clock time
three-thirty|3 30 clock thirty three time
four o’clock|4 00 clock time
four-thirty|30 4 clock four thirty time
five o’clock|5 00 clock time
five-thirty|30 5 clock five thirty time
six o’clock|6 00 clock time
six-thirty|30 6 clock six thirty
seven o’clock|0 7 00 clock
seven-thirty|30 7 clock seven thirty
eight o’clock|8 00 clock time
eight-thirty|30 8 clock eight thirty time
nine o’clock|9 00 clock time
nine-thirty|30 9 clock nine thirty time
ten o’clock|0 10 00 clock
ten-thirty|10 30 clock ten thirty time
eleven o’clock|11 00 clock time
eleven-thirty|11 30 clock eleven thirty time
new moon|dark space
waxing crescent moon|dreams space
first quarter moon|space
waxing gibbous moon|space
full moon|space
waning gibbous moon|space
last quarter moon|space
waning crescent moon|space
crescent moon|ramadan space
new moon face|space
first quarter moon face|space
last quarter moon face|dreams
thermometer|weather
sun|bright rays space sunny weather
full moon face|bright
sun with face|beach bright day heat shine sunny sunshine weather
ringed planet|saturn saturnine
star|astronomy medium stars white
glowing star|glittery glow night shining sparkle win
shooting star|falling night space
milky way|space
cloud|weather
sun behind cloud|cloudy weather
cloud with lightning and rain|thunder thunderstorm
sun behind small cloud|weather
sun behind large cloud|weather
sun behind rain cloud|weather
cloud with rain|weather
cloud with snow|cold weather
cloud with lightning|weather
tornado|cloud weather whirlwind
fog|cloud weather
wind face|blow cloud
cyclone|dizzy hurricane twister typhoon weather
rainbow|gay genderqueer glbt glbtq lesbian lgbt lgbtq lgbtqia nature pride queer rain trans transgender weather
closed umbrella|clothing rain
umbrella|clothing rain
umbrella with rain drops|clothing drop weather
umbrella on ground|rain sun
high voltage|danger electric electricity lightning nature thunder thunderbolt zap
snowflake|cold snow weather
snowman|cold man snow
snowman without snow|cold man
comet|space
fire|af burn flame hot lit litaf tool
droplet|cold comic drop nature sad sweat tear water weather
water wave|nature ocean surf surfer surfing
jack-o-lantern|celebration halloween jack lantern pumpkin
Christmas tree|celebration
fireworks|boom celebration entertainment yolo
sparkler|boom celebration fireworks sparkle
firecracker|dynamite explosive fire fireworks light pop popping spark
sparkles|* magic sparkle star
balloon|birthday celebrate celebration
party popper|awesome birthday celebrate celebration excited hooray tada woohoo
confetti ball|celebrate celebration party woohoo
tanabata tree|banner celebration Japanese
pine decoration|bamboo celebration Japanese plant
Japanese dolls|celebration doll festival
carp streamer|celebration
wind chime|bell celebration
moon viewing ceremony|celebration
red envelope|gift good hóngbāo lai luck money see
ribbon|celebration
wrapped gift|birthday bow box celebration christmas present surprise
reminder ribbon|celebration
admission tickets|ticket
ticket|admission stub
military medal|award celebration
trophy|champion champs prize slay sport victory win winning
sports medal|award gold winner
1st place medal|first gold
2nd place medal|second silver
3rd place medal|bronze third
soccer ball|football futbol sport
baseball|ball sport
softball|ball glove sports underarm
basketball|ball hoop sport
volleyball|ball game
american football|ball bowl sport super
rugby football|ball sport
tennis|ball racquet sport
flying disc|ultimate
bowling|ball game sport strike
cricket game|ball bat
field hockey|ball game stick
ice hockey|game puck stick
lacrosse|ball goal sports stick
ping pong|ball bat game paddle pingpong table tennis
badminton|birdie game racquet shuttlecock
boxing glove|
martial arts uniform|judo karate taekwondo
goal net|
flag in hole|golf sport
ice skate|skating
fishing pole|entertainment fish sport
diving mask|scuba snorkeling
running shirt|athletics sash
skis|ski snow sport
sled|luge sledge sleigh snow toboggan
curling stone|game rock
bullseye|bull dart direct entertainment game hit target
yo-yo|fluctuate toy
kite|fly soar
water pistol|gun handgun revolver tool weapon
pool 8 ball|8ball billiard eight game
crystal ball|fairy fairytale fantasy fortune future magic tale tool
magic wand|magician witch wizard
video game|controller entertainment
joystick|game video videogame
slot machine|casino gamble gambling game slots
game die|dice entertainment
puzzle piece|clue interlocking jigsaw
teddy bear|plaything plush stuffed toy
piñata|candy celebrate celebration cinco de festive mayo party pinada pinata
mirror ball|dance disco glitter party
nesting dolls|babooshka baboushka babushka doll matryoshka russia
spade suit|card game
heart suit|card emotion game hearts
diamond suit|card game
club suit|card clubs game
chess pawn|dupe expendable
joker|card game wildcard
mahjong red dragon|game
flower playing cards|card game Japanese
performing arts|actor actress art entertainment mask theater theatre thespian
framed picture|art frame museum painting
artist palette|art artsy arty colorful creative entertainment museum painter painting
thread|needle sewing spool string
sewing needle|embroidery sew stitches sutures tailoring thread
yarn|ball crochet knit
knot|cord rope tangled tie twine twist
glasses|clothing eye eyeglasses eyewear
sunglasses|dark eye eyewear glasses
goggles|dive eye protection scuba swimming welding
lab coat|clothes doctor dr experiment jacket scientist white
safety vest|emergency
necktie|clothing employed serious shirt tie
t-shirt|blue casual clothes clothing collar dressed shirt shopping tshirt weekend
jeans|blue casual clothes clothing denim dressed pants shopping trousers weekend
scarf|bundle cold neck up
gloves|hand
coat|brr bundle cold jacket up
socks|stocking
dress|clothes clothing dressed fancy shopping
kimono|clothing comfortable
sari|clothing dress
one-piece swimsuit|bathing suit
briefs|bathing one-piece suit swimsuit underwear
shorts|bathing pants suit swimsuit underwear
bikini|bathing beach clothing pool suit swim
woman’s clothes|blouse clothing collar dress dressed lady shirt shopping woman
folding hand fan|clack clap cool cooling dance flirt flutter hot shy
purse|clothes clothing coin dress fancy handbag shopping
handbag|bag clothes clothing dress lady purse shopping
clutch bag|clothes clothing dress handbag pouch purse
shopping bags|bag hotel
backpack|backpacking bag bookbag education rucksack satchel school
thong sandal|beach flip flop sandals shoe thongs zōri
man’s shoe|brown clothes clothing feet foot kick man shoes shopping
running shoe|athletic clothes clothing fast kick shoes shopping sneaker tennis
hiking boot|backpacking brown camping outdoors shoe
flat shoe|ballet comfy flats slip-on slipper
high-heeled shoe|clothes clothing dress fashion heel heels shoes shopping stiletto woman
woman’s sandal|clothing shoe woman
ballet shoes|dance
woman’s boot|clothes clothing dress shoe shoes shopping woman
hair pick|Afro comb groom
crown|clothing family king medieval queen royal royalty win
woman’s hat|clothes clothing garden hats party woman
top hat|clothes clothing fancy formal magic tophat
graduation cap|celebration clothing education hat scholar
billed cap|baseball bent dad hat
military helmet|army soldier war warrior
rescue worker’s helmet|aid cross face hat
prayer beads|clothing necklace religion
lipstick|cosmetics date makeup
ring|diamond engaged engagement married romance shiny sparkling wedding
gem stone|diamond engagement jewel money romance wedding
muted speaker|mute quiet silent sound
speaker low volume|soft sound
speaker medium volume|sound
speaker high volume|loud music sound
loudspeaker|address communication loud public sound
megaphone|cheering sound
postal horn|post
bell|break church sound
bell with slash|forbidden mute no not prohibited quiet silent sound
musical score|music note
musical note|music sound
musical notes|music note sound
studio microphone|mic music
level slider|music
control knobs|music
microphone|karaoke mic music sing sound
headphone|earbud sound
radio|entertainment tbt video
saxophone|instrument music sax
accordion|box concertina instrument music squeeze squeezebox
guitar|instrument music strat
musical keyboard|instrument music piano
trumpet|instrument music
violin|instrument music
banjo|music stringed
drum|drumsticks music
long drum|beat conga instrument rhythm
maracas|cha dance instrument music party percussion rattle shake shaker
flute|band fife flautist instrument marching music orchestra piccolo pipe recorder woodwind
mobile phone|cell communication telephone
mobile phone with arrow|build call cell communication receive telephone
telephone|phone
telephone receiver|communication phone voip
pager|communication
fax machine|communication
battery|
low battery|drained electronic energy power
electric plug|electricity
laptop|computer office pc personal
desktop computer|monitor
printer|computer
keyboard|computer
computer mouse|
trackball|computer
computer disk|minidisk optical
floppy disk|computer
optical disk|blu-ray CD computer dvd
dvd|Blu-ray cd computer disk optical
abacus|calculation calculator
movie camera|bollywood cinema film hollywood record
film frames|cinema movie
film projector|cinema movie video
clapper board|action movie
television|tv video
camera|photo selfie snap tbt trip video
camera with flash|video
video camera|camcorder tbt
videocassette|old school tape vcr vhs video
magnifying glass tilted left|lab left-pointing science search tool
magnifying glass tilted right|contact lab right-pointing science search tool
candle|light
light bulb|comic electric idea
flashlight|electric light tool torch
red paper lantern|bar light restaurant
diya lamp|light oil
notebook with decorative cover|book decorated education school writing
closed book|education
open book|education fantasy knowledge library novels reading
green book|education fantasy library reading
blue book|education fantasy library reading
orange book|education fantasy library reading
books|book education fantasy knowledge library novels reading school study
notebook|
ledger|notebook
page with curl|document paper
scroll|paper
page facing up|document paper
newspaper|communication news paper
rolled-up newspaper|news paper rolled
bookmark tabs|mark marker
bookmark|mark
label|tag
money bag|bank bet billion cash cost dollar gold million moneybag paid paying pot rich win
coin|dollar euro gold metal money rich silver treasure
yen banknote|bank bill currency money note
dollar banknote|bank bill currency money note
euro banknote|100 bank bill currency money note rich
pound banknote|bank bill billion cash currency money note pounds
money with wings|bank banknote bill billion cash dollar fly million note pay
credit card|bank cash charge money pay
receipt|accounting bookkeeping evidence invoice proof
chart increasing with yen|bank currency graph growth market money rise trend upward
envelope|e-mail email letter
e-mail|email letter mail
incoming envelope|delivering e-mail email letter mail receive sent
envelope with arrow|communication down e-mail email letter mail outgoing send sent
outbox tray|box email letter mail sent
inbox tray|box email letter mail receive zero
package|box communication delivery parcel shipping
closed mailbox with raised flag|communication mail postbox
closed mailbox with lowered flag|mail postbox
open mailbox with raised flag|mail postbox
open mailbox with lowered flag|mail postbox
postbox|mail mailbox
ballot box with ballot|
pencil|
black nib|pen
fountain pen|
pen|ballpoint
paintbrush|painting
crayon|
memo|communication media notes pencil
briefcase|office
file folder|
open file folder|
card index dividers|
calendar|date
tear-off calendar|
spiral notepad|note pad
spiral calendar|pad
card index|old rolodex school
chart increasing|data graph growth right trend up upward
chart decreasing|data down downward graph negative trend
bar chart|data graph
clipboard|do list notes
pushpin|collage pin
round pushpin|location map pin
paperclip|
linked paperclips|link paperclip
straight ruler|angle edge math straightedge
triangular ruler|angle math rule set slide triangle
scissors|cut cutting paper tool
card file box|
file cabinet|filing paper
wastebasket|can garbage trash waste
locked|closed lock private
unlocked|cracked lock open unlock
locked with pen|ink lock nib privacy
locked with key|bike closed lock secure
key|keys lock major password unlock
old key|clue lock
hammer|home improvement repairs tool
axe|ax chop hatchet split wood
pick|hammer mining tool
hammer and pick|tool
hammer and wrench|spanner tool
dagger|knife weapon
crossed swords|weapon
bomb|boom comic dangerous explosion hot
boomerang|rebound repercussion weapon
bow and arrow|archer archery Sagittarius tool weapon zodiac
shield|weapon
carpentry saw|carpenter cut lumber tool trim
wrench|home improvement spanner tool
screwdriver|flathead handy screw tool
nut and bolt|home improvement tool
gear|cog cogwheel tool
clamp|compress tool vice
balance scale|justice Libra scales tool weight zodiac
white cane|accessibility blind probing
link|links
broken chain|break breaking cuffs freedom
chains|chain
hook|catch crook curve ensnare point selling
toolbox|box chest mechanic red tool
magnet|attraction horseshoe magnetic negative positive shape u
ladder|climb rung step
alembic|chemistry tool
test tube|chemist chemistry experiment lab science
petri dish|bacteria biologist biology culture lab
dna|biologist evolution gene genetics life
microscope|experiment lab science tool
telescope|contact extraterrestrial science tool
satellite antenna|aliens contact dish science
syringe|doctor flu medicine needle shot sick tool vaccination
drop of blood|bleed donation injury medicine menstruation
pill|doctor drugs medicated medicine pills sick vitamin
adhesive bandage|
crutch|aid cane disability help hurt injured mobility stick
stethoscope|doctor heart medicine
x-ray|bones doctor medical skeleton skull xray
door|back closet front
elevator|accessibility hoist lift
mirror|makeup reflection reflector speculum
window|air frame fresh opening transparent view
bed|hotel sleep
couch and lamp|hotel
chair|seat sit
toilet|bathroom
plunger|cup force plumber poop suction toilet
shower|water
bathtub|bath
mouse trap|bait cheese lure mousetrap snare
razor|sharp shave
lotion bottle|moisturizer shampoo sunscreen
safety pin|diaper punk rock
broom|cleaning sweeping witch
basket|farming laundry picnic
roll of paper|toilet towels
bucket|cask pail vat
soap|bar bathing clean cleaning lather soapdish
bubbles|bubble burp clean floating pearl soap underwater
toothbrush|bathroom brush clean dental hygiene teeth toiletry
sponge|absorbing cleaning porous soak
fire extinguisher|extinguish quench
shopping cart|trolley
cigarette|smoking
coffin|dead death vampire
headstone|cemetery dead grave graveyard memorial rip tomb tombstone
funeral urn|ashes death
nazar amulet|bead blue charm evil-eye talisman
hamsa|amulet Fatima fortune guide hand Mary Miriam palm protect protection
moai|face moyai statue stoneface travel
placard|card demonstration notice picket plaque protest sign
identification card|credentials document ID license security
ATM sign|automated bank cash money teller
litter in bin sign|litterbin
potable water|drinking
wheelchair symbol|access handicap
men’s room|bathroom lavatory man restroom toilet WC
women’s room|bathroom lavatory restroom toilet WC woman
restroom|bathroom lavatory toilet WC
baby symbol|changing
water closet|bathroom lavatory restroom toilet WC
passport control|
customs|packing
baggage claim|arrived bags case checked journey packing plane ready travel trip
left luggage|baggage case locker
warning|caution
children crossing|child pedestrian traffic
no entry|do fail forbidden not pass prohibited traffic
prohibited|entry forbidden no not smoke
no bicycles|bicycle bike forbidden not prohibited
no smoking|forbidden not prohibited smoke
no littering|forbidden litter not prohibited
non-potable water|dry non-drinking prohibited
no pedestrians|forbidden not pedestrian prohibited
no mobile phones|cell forbidden not phone prohibited telephone
no one under eighteen|18 age forbidden not prohibited restriction underage
radioactive|sign
biohazard|sign
up arrow|cardinal direction north
up-right arrow|direction intercardinal northeast
right arrow|cardinal direction east
down-right arrow|direction intercardinal southeast
down arrow|cardinal direction south
down-left arrow|direction intercardinal southwest
left arrow|cardinal direction west
up-left arrow|direction intercardinal northwest
up-down arrow|
left-right arrow|
right arrow curving left|
left arrow curving right|
right arrow curving up|
right arrow curving down|
clockwise vertical arrows|arrow refresh reload
counterclockwise arrows button|again anticlockwise arrow deja refresh rewindershins vu
BACK arrow|
END arrow|
ON! arrow|mark
SOON arrow|brb omw
TOP arrow|homie up
place of worship|pray religion
atom symbol|atheist
om|Hindu religion
star of David|Jew Jewish judaism religion
wheel of dharma|Buddhist religion
yin yang|difficult lives religion tao taoist total yinyang
latin cross|christ Christian religion
orthodox cross|Christian religion
star and crescent|islam Muslim ramadan religion
peace symbol|healing peaceful
menorah|candelabrum candlestick hanukkah jewish judaism religion
dotted six-pointed star|fortune jewish judaism
khanda|Deg Fateh Khalsa religion Sikh Sikhism Tegh
Aries|horoscope ram zodiac
Taurus|bull horoscope ox zodiac
Gemini|horoscope twins zodiac
Cancer|crab horoscope zodiac
Leo|horoscope lion zodiac
Virgo|horoscope zodiac
Libra|balance horoscope justice scales zodiac
Scorpio|horoscope scorpion Scorpius zodiac
Sagittarius|archer horoscope zodiac
Capricorn|goat horoscope zodiac
Aquarius|bearer horoscope water zodiac
Pisces|fish horoscope zodiac
Ophiuchus|bearer serpent snake zodiac
shuffle tracks button|arrow crossed
repeat button|arrow clockwise
repeat single button|arrow clockwise once
play button|arrow right triangle
fast-forward button|arrow double fast forward
next track button|arrow scene triangle
play or pause button|arrow right triangle
reverse button|arrow left triangle
fast reverse button|arrow double rewind
last track button|arrow previous scene triangle
upwards button|arrow red up
fast up button|arrow double
downwards button|arrow down red
fast down button|arrow double
pause button|bar double vertical
stop button|square
record button|circle
eject button|
cinema|camera film movie
dim button|brightness low
bright button|brightness light
antenna bars|bar cell communication mobile phone signal telephone
wireless|broadband computer connectivity hotspot internet network router smartphone wi-fi wifi wlan
vibration mode|cell communication mobile phone telephone
mobile phone off|cell telephone
female sign|woman
male sign|man
transgender symbol|
multiply|× cancel multiplication sign x
plus|+
minus|- − heavy math sign
divide|÷ division heavy math sign
heavy equals sign|answer equal equality math
infinity|forever unbounded universal
double exclamation mark|! !! bangbang punctuation
exclamation question mark|! !? ? interrobang punctuation
red question mark|? punctuation
white question mark|? outlined punctuation
white exclamation mark|! outlined punctuation
red exclamation mark|! punctuation
wavy dash|punctuation
currency exchange|bank money
heavy dollar sign|billion cash charge currency million money pay
medical symbol|aesculapius medicine staff
recycling symbol|recycle
fleur-de-lis|knights
trident emblem|anchor poseidon ship tool
name badge|
Japanese symbol for beginner|chevron green leaf tool yellow
hollow red circle|heavy large o
check mark button|✓ checked checkmark complete completed done fixed tick
check box with check|✓ ballot checked done off tick
check mark|✓ checked checkmark done heavy tick
cross mark|× cancel multiplication multiply x
cross mark button|× multiplication multiply square x
curly loop|curl
double curly loop|curl
part alternation mark|
eight-spoked asterisk|*
eight-pointed star|*
sparkle|*
copyright|C
registered|R
trade mark|TM trademark
keycap: #|
keycap: *|
keycap: 0|zero
keycap: 1|one
keycap: 2|two
keycap: 3|three
keycap: 4|four
keycap: 5|five
keycap: 6|six
keycap: 7|seven
keycap: 8|eight
keycap: 9|nine
keycap: 10|
input latin uppercase|ABCD letters
input latin lowercase|abcd letters
input numbers|1234
input symbols|& % ♪ 〒
input latin letters|abc alphabet
A button (blood type)|blood type
AB button (blood type)|blood type
B button (blood type)|blood type
CL button|
COOL button|
FREE button|
information|I
ID button|identity
circled M|circle
NEW button|
NG button|
O button (blood type)|blood type
OK button|okay
P button|parking
SOS button|help
UP! button|mark UP
VS button|versus
Japanese “here” button|here katakana
Japanese “service charge” button|charge katakana service
Japanese “monthly amount” button|amount ideograph monthly
Japanese “not free of charge” button|charge ideograph not
Japanese “reserved” button|ideograph reserved
Japanese “bargain” button|bargain ideograph
Japanese “discount” button|discount ideograph
Japanese “free of charge” button|charge free ideograph
Japanese “prohibited” button|ideograph prohibited
Japanese “acceptable” button|acceptable ideograph
Japanese “application” button|application ideograph
Japanese “passing grade” button|grade ideograph passing
Japanese “vacancy” button|ideograph vacancy
Japanese “congratulations” button|congratulations ideograph
Japanese “secret” button|ideograph secret
Japanese “open for business” button|business ideograph open
Japanese “no vacancy” button|ideograph no vacancy
red circle|geometric
orange circle|
yellow circle|
green circle|
blue circle|geometric
purple circle|
brown circle|
black circle|geometric
white circle|geometric
red square|card penalty
orange square|
yellow square|card penalty
green square|
blue square|
purple square|
brown square|
black large square|geometric
white large square|geometric
black medium square|geometric
white medium square|geometric
black medium-small square|geometric
white medium-small square|geometric
black small square|geometric
white small square|geometric
large orange diamond|geometric
large blue diamond|geometric
small orange diamond|geometric
small blue diamond|geometric
red triangle pointed up|geometric
red triangle pointed down|geometric
diamond with a dot|comic geometric
radio button|geometric
white square button|geometric outlined
black square button|geometric
chequered flag|checkered finish flags game race racing sport win
triangular flag|construction golf post
crossed flags|celebration cross Japanese
black flag|waving
white flag|waving
rainbow flag|bisexual gay genderqueer glbt glbtq lesbian lgbt lgbtq lgbtqia pride queer trans transgender
transgender flag|blue light pink white
pirate flag|Jolly plunder Roger treasure
flag: Ascension Island|
flag: Andorra|
flag: United Arab Emirates|
flag: Afghanistan|
flag: Antigua & Barbuda|
flag: Anguilla|
flag: Albania|
flag: Armenia|
flag: Angola|
flag: Antarctica|
flag: Argentina|
flag: American Samoa|
flag: Austria|
flag: Australia|
flag: Aruba|
flag: Åland Islands|
flag: Azerbaijan|
flag: Bosnia & Herzegovina|
flag: Barbados|
flag: Bangladesh|
flag: Belgium|
flag: Burkina Faso|
flag: Bulgaria|
flag: Bahrain|
flag: Burundi|
flag: Benin|
flag: St. Barthélemy|
flag: Bermuda|
flag: Brunei|
flag: Bolivia|
flag: Caribbean Netherlands|
flag: Brazil|
flag: Bahamas|
flag: Bhutan|
flag: Bouvet Island|
flag: Botswana|
flag: Belarus|
flag: Belize|
flag: Canada|
flag: Cocos (Keeling) Islands|
flag: Congo - Kinshasa|
flag: Central African Republic|
flag: Congo - Brazzaville|
flag: Switzerland|
flag: Côte d’Ivoire|
flag: Cook Islands|
flag: Chile|
flag: Cameroon|
flag: China|
flag: Colombia|
flag: Clipperton Island|
flag: Costa Rica|
flag: Cuba|
flag: Cape Verde|
flag: Curaçao|
flag: Christmas Island|
flag: Cyprus|
flag: Czechia|
flag: Germany|
flag: Diego Garcia|
flag: Djibouti|
flag: Denmark|
flag: Dominica|
flag: Dominican Republic|
flag: Algeria|
flag: Ceuta & Melilla|
flag: Ecuador|
flag: Estonia|
flag: Egypt|
flag: Western Sahara|
flag: Eritrea|
flag: Spain|
flag: Ethiopia|
flag: European Union|
flag: Finland|
flag: Fiji|
flag: Falkland Islands|
flag: Micronesia|
flag: Faroe Islands|
flag: France|
flag: Gabon|
flag: United Kingdom|
flag: Grenada|
flag: Georgia|
flag: French Guiana|
flag: Guernsey|
flag: Ghana|
flag: Gibraltar|
flag: Greenland|
flag: Gambia|
flag: Guinea|
flag: Guadeloupe|
flag: Equatorial Guinea|
flag: Greece|
flag: South Georgia & South Sandwich Islands|
flag: Guatemala|
flag: Guam|
flag: Guinea-Bissau|
flag: Guyana|
flag: Hong Kong SAR China|
flag: Heard & McDonald Islands|
flag: Honduras|
flag: Croatia|
flag: Haiti|
flag: Hungary|
flag: Canary Islands|
flag: Indonesia|
flag: Ireland|
flag: Israel|
flag: Isle of Man|
flag: India|
flag: British Indian Ocean Territory|
flag: Iraq|
flag: Iran|
flag: Iceland|
flag: Italy|
flag: Jersey|
flag: Jamaica|
flag: Jordan|
flag: Japan|
flag: Kenya|
flag: Kyrgyzstan|
flag: Cambodia|
flag: Kiribati|
flag: Comoros|
flag: St. Kitts & Nevis|
flag: North Korea|
flag: South Korea|
flag: Kuwait|
flag: Cayman Islands|
flag: Kazakhstan|
flag: Laos|
flag: Lebanon|
flag: St. Lucia|
flag: Liechtenstein|
flag: Sri Lanka|
flag: Liberia|
flag: Lesotho|
flag: Lithuania|
flag: Luxembourg|
flag: Latvia|
flag: Libya|
flag: Morocco|
flag: Monaco|
flag: Moldova|
flag: Montenegro|
flag: St. Martin|
flag: Madagascar|
flag: Marshall Islands|
flag: North Macedonia|
flag: Mali|
flag: Myanmar (Burma)|
flag: Mongolia|
flag: Macao SAR China|
flag: Northern Mariana Islands|
flag: Martinique|
flag: Mauritania|
flag: Montserrat|
flag: Malta|
flag: Mauritius|
flag: Maldives|
flag: Malawi|
flag: Mexico|
flag: Malaysia|
flag: Mozambique|
flag: Namibia|
flag: New Caledonia|
flag: Niger|
flag: Norfolk Island|
flag: Nigeria|
flag: Nicaragua|
flag: Netherlands|
flag: Norway|
flag: Nepal|
flag: Nauru|
flag: Niue|
flag: New Zealand|
flag: Oman|
flag: Panama|
flag: Peru|
flag: French Polynesia|
flag: Papua New Guinea|
flag: Philippines|
flag: Pakistan|
flag: Poland|
flag: St. Pierre & Miquelon|
flag: Pitcairn Islands|
flag: Puerto Rico|
flag: Palestinian Territories|
flag: Portugal|
flag: Palau|
flag: Paraguay|
flag: Qatar|
flag: Réunion|
flag: Romania|
flag: Serbia|
flag: Russia|
flag: Rwanda|
flag: Saudi Arabia|
flag: Solomon Islands|
flag: Seychelles|
flag: Sudan|
flag: Sweden|
flag: Singapore|
flag: St. Helena|
flag: Slovenia|
flag: Svalbard & Jan Mayen|
flag: Slovakia|
flag: Sierra Leone|
flag: San Marino|
flag: Senegal|
flag: Somalia|
flag: Suriname|
flag: South Sudan|
flag: São Tomé & Príncipe|
flag: El Salvador|
flag: Sint Maarten|
flag: Syria|
flag: Eswatini|
flag: Tristan da Cunha|
flag: Turks & Caicos Islands|
flag: Chad|
flag: French Southern Territories|
flag: Togo|
flag: Thailand|
flag: Tajikistan|
flag: Tokelau|
flag: Timor-Leste|
flag: Turkmenistan|
flag: Tunisia|
flag: Tonga|
flag: Türkiye|
flag: Trinidad & Tobago|
flag: Tuvalu|
flag: Taiwan|
flag: Tanzania|
flag: Ukraine|
flag: Uganda|
flag: U.S. Outlying Islands|
flag: United Nations|
flag: United States|
flag: Uruguay|
flag: Uzbekistan|
flag: Vatican City|
flag: St. Vincent & Grenadines|
flag: Venezuela|
flag: British Virgin Islands|
flag: U.S. Virgin Islands|
flag: Vietnam|
flag: Vanuatu|
flag: Wallis & Futuna|
flag: Samoa|
flag: Kosovo|
flag: Yemen|
flag: Mayotte|
flag: South Africa|
flag: Zambia|
flag: Zimbabwe|
flag: England|
flag: Scotland|
flag: Wales|''',
  'de': r'''
grinsendes Gesicht|froh fröhlich grinsen haha lachen lol lustig Smiley
grinsendes Gesicht mit großen Augen|fröhlich glücklich grinsen große lächeln lachen lol lustig Mund offen Smiley
grinsendes Gesicht mit lachenden Augen|fröhlich geschlossen glücklich grinsen lächeln lachen lol lustig Mund offen Smiley witzig
strahlendes Gesicht mit lachenden Augen|fröhlich grinsen happy lächeln lachen lustig Smiley strahlen Zähne
Grinsegesicht mit zugekniffenen Augen|geschlossen Gesicht grinsen haha hehe hihi lachen lol lustig Mund offen Smiley witzig zugekniffen zusammengekniffen
grinsendes Gesicht mit Schweißtropfen|grinsen lächeln lachen lustig Mund nervös offen Schweiß schwitzen Smiley
sich vor Lachen auf dem Boden wälzen|Gesicht haha hehe lol lustig muahaha rofl Smiley Tränen witzig
Gesicht mit Freudentränen|Freude fröhlich haha happy hehe hihi lachen lol lustig muahaha rofl Smiley Tränen witzig
leicht lächelndes Gesicht|lächeln Smiley
umgekehrtes Gesicht|auf dem Kopf lächeln Smiley stehen umgekehrt
schmelzendes Gesicht|auflösen beschämt flüssig Hitze Sarkasmus sarkastisch schmelzen schwitzen Smiley verschwinden
zwinkerndes Gesicht|Auge flirten sexy Smiley zudrücken zugedrückt zukneifen zuzwinkern Zwinkern
lächelndes Gesicht mit lachenden Augen|erröten Freude freundlich glücklich lächeln lachen rot Wangen
lächelndes Gesicht mit Heiligenschein|brav Engel glücklich Lächeln lieb seelig Smiley
lächelndes Gesicht mit Herzen|3 anhimmeln bewundern HDGDL HDL Herzchen lächeln lieb Liebe Smiley verknallt verliebt verzückt
lächelndes Gesicht mit herzförmigen Augen|glücklich Herzen herzförmig lächeln Liebe Smiley verliebt
überwältigt|aufgeregt Augen Gesicht grinsen Smiley Star Stern wow
Kuss zuwerfendes Gesicht|flirten Küsschen küssen lieb Smiley zuwerfen
küssendes Gesicht|flirten HDL Knutsch Kuss küssen Smiley xoxo
lächelndes Gesicht|fröhlich lächeln rot Smiley Wangen
küssendes Gesicht mit geschlossenen Augen|geschlossen Knutsch Kuss Küsschen küssen rot Smiley ugen Wangen
küssendes Gesicht mit lächelnden Augen|flirten knutsch Kuss küssen lächeln Smiley
lachendes Gesicht mit Träne|berührt dankbar erleichtert Freudenträne gerührt lächeln Smiley stolz
sich die Lippen leckendes Gesicht|lächeln lecker leckeres Essen leckender Smiley Zunge
Gesicht mit herausgestreckter Zunge|ätsch bäh herausgestreckt lachen lustig Smiley
zwinkerndes Gesicht mit herausgestreckter Zunge|Auge herausgestreckt herausstrecken Smiley zudrücken zugedrückt Zwinkern
irres Gesicht|Auge Augen groß irre klein Smiley verrückt
Gesicht mit herausgestreckter Zunge und zusammengekniffenen Augen|Auge bäh ekel herausgestreckt herausstrecken igitt schmeck schrecklich Smiley zusammengekniffen zusammenkneifen
Gesicht mit Dollarzeichen|Dollar Geld Mund Smiley Zunge
Gesicht mit umarmenden Händen|drücken Hände Smiley umarmen Umarmung
verlegen kicherndes Gesicht|haha Hand hihi Huch kichern lachen Mund rot Smiley Wangen
Gesicht mit offenen Augen und Hand über dem Mund|Erschrecken Erstaunen Furcht geschockt offen OMG Schock Smiley Überraschung Unglauben Verlegenheit
Gesicht mit durch die Finger linsendem Auge|gebannt hervorlugen linsen schüchtern Smiley spähen starren verlegen
ermahnendes Gesicht|ermahnen Finger leise psst pst Ruhe ruhig sch Smiley
nachdenkendes Gesicht|fragen grübeln hm komisch nachdenken nachdenklich Smiley wundern
salutierendes Gesicht|Aye jawohl jawoll Militär ok Respekt salutieren Smiley zu Befehl
Gesicht mit Reißverschlussmund|Geheimnis halten Mund Reißverschluss schweigen Smiley wahren
Gesicht mit hochgezogenen Augenbrauen|argwöhnisch hochgezogen misstrauen skeptisch Smiley stutzig Zweifel
neutrales Gesicht|ausdruckslos kommentarlos neutral Smiley todernst unbeeindruckt
ausdrucksloses Gesicht|ausdruckslos kommentarlos selbstgefällig Smiley unbeeindruckt unglaublich
Gesicht ohne Mund|kein Smiley sprachlos
gestricheltes Gesicht|depressiv deprimiert egal gestrichelt introvertiert Smiley traurig unsichtbar verschwinden verstecken
Gesicht in Wolken|geistesabwesend im Nebel Kopf
süffisant lächelndes Gesicht|feixen flirten lächeln Mundwinkel schief Smiley
verstimmtes Gesicht|langweilig Smiley traurig unglücklich unzufrieden verstimmt
Augen verdrehendes Gesicht|genervt meinetwegen nerv ohje rollen Smiley verdrehen verrollen
Grimassen schneidendes Gesicht|Grimasse peinlich schneiden Smiley verziehen Zähne
Gesicht, das ausatmet|ausatmen erleichtert erschöpft husten puh pusten schnaufen Seufz seufzen Smiley
lügendes Gesicht|Lüge Nase Pinocchio Schwindel
zitterndes Doppelgesicht|Erdbeben Gesicht OMG Panik Schock Smiley überrascht verrückt vibrieren wow zittern
Kopfschütteln|nein Schütteln
Kopfnicken|ja Nicken
erleichtertes Gesicht|Augen entspannt erleichtert geschlossen Smiley Zen zufrieden
nachdenkliches Gesicht|enttäuscht nachdenklich schrecklich Smiley traurig verlieren verloren
schläfriges Gesicht|gute müde Nacht schläfrig Smiley traurig
sabberndes Gesicht|sabbern Smiley
schlafendes Gesicht|dösen einschlafen gähnen gute Nacht langweilig Mittagsschlaf müde Nickerchen Schlaf schlafen Smiley zzz
Gesicht mit Atemschutzmaske|Arzt Bazillen erkältet krank Krankheit Mund Mundschutz Schutzmaske Smiley Viren Virus
Gesicht mit Fieberthermometer|Fieber krank messen Smiley Thermometer
Gesicht mit Kopfverband|aua autsch Kopf Schmerzen Smiley Verband Verletzung
würgendes Gesicht|ekel eklig erbrechen grün igitt Smiley Übelkeit übergeben widerlich würgen
kotzendes Gesicht|brechen erbrechen kotzen krank schlecht Smiley speien spucken übel übergeben
niesendes Gesicht|erkältet Erkältung Gesundheit Grippe hatschi krank Nase niesen putzen Smiley Taschentuch
schwitzendes Gesicht|erhitzt Fieber fiebrig heiß herausstrecken Hitze Hitzschlag rot schnaufen schwitzen Smiley Zunge
frierendes Gesicht|bibbern blau eisig erfrieren frieren frösteln frostig kalt Smiley unter Null Zähne Zähneklappern zittern
schwindeliges Gesicht|angeheitert angeschwipst angetrunken benebelt berauscht beschwipst betrunken gewellt Mund schwindelig schwindlig Smiley
benommenes Gesicht|Augen benommen ko krank Kreuze schwindelig schwindlig Smiley
Gesicht mit Spiralen als Augen|Höhenangst Hypnose hypnotisiert omg schwindelig schwindlig Smiley verwirrt wirr
explodierender Kopf|entsetzt explodieren geschockt Gesicht Schock schockiert Smiley überwältigt unglaublich
Gesicht mit Cowboyhut|Cowboy Cowgirl Hut Smiley
Partygesicht|aufgeregt Feier Fest fröhlich Geburtstag Gesicht Glückwunsch Hurra Hut Party Smiley Überraschung
verkleidet|Brille Gesicht incognito inkognito Maske Nase Nasenbrille Person Smiley spionieren verdeckt Verkleidung
lächelndes Gesicht mit Sonnenbrille|cool lächeln Smiley
Strebergesicht|Brille Gesicht intelligent klug Nerd schlau Schlaumeier smart Smiley Streber
Gesicht mit Monokel|elegant reich Smiley
verwundertes Gesicht|keine Ahnung Smiley traurig verwirrt verwundert weiß nicht
Gesicht mit schrägem Mund|enttäuscht genervt hmpf keine Ahnung langweilig skeptisch Smiley unsicher zweifelnd
besorgtes Gesicht|besorgt Smiley sorgen traurig
betrübtes Gesicht|betrübt schade Smiley traurig
düsteres Gesicht|deprimiert düster Smiley stirnrunzelnd traurig
Gesicht mit offenem Mund|erstaunt offen omg schockiert unglaublich vergessen wow
verdutztes Gesicht|erstaunt omg Smiley sprachlos verdutzt
erstauntes Gesicht|erstaunt nee omg schockiert Smiley verwundert
errötetes Gesicht mit großen Augen|erröten groß peinlich rot Scham schämen Smiley überrascht verlegen Wangen
bettelndes Gesicht|anflehen Augen betteln bettelnd bitte bitten flehend groß Kulleraugen Smiley traurig Welpenaugen
Gesicht, das Tränen zurückhält|aufgebracht dankbar Freude Freudentränen gerührt Rührung Smiley stolz weinen zurückhalten
entsetztes Gesicht|entsetzt Mund offen schockiert Smiley verwundert
qualvolles Gesicht|arm leidend qualvoll Smiley vergessen wow
ängstliches Gesicht|Angst ängstlich besorgt
besorgtes Gesicht mit Schweißtropfen|Angst ängstlich Angstschweiß besorgt Mund nervös offen Schweiß
trauriges aber erleichtertes Gesicht|ängstlich enttäuscht erleichtert knapp Schweiß traurig
weinendes Gesicht|Smiley Träne traurig weinen
heulendes Gesicht|flennen heulen schluchzen Smiley Tränen Tränenfluss traurig weinen
vor Angst schreiendes Gesicht|ängstlich Munch omg Panik Schrei schreien schreiend
verwirrtes Gesicht|bestürzt frustriert konfus Smiley verwirrt verzweifelt
entschlossenes Gesicht|ausdauernd durchhalten Fokus Konzentration konzentrieren Kopfschmerzen
enttäuschtes Gesicht|enttäuscht leider schade Smiley traurig verloren
bedrücktes Gesicht mit Schweiß|Angstschweiß Augen bedrückt geschlossen Kopfschmerzen Smiley
erschöpftes Gesicht|erschöpft Fehlschlag hungrig müde nein Smiley unglücklich
müdes Gesicht|müde niesen Smiley traurig
gähnendes Gesicht|gähnen gähnend gelangweilt langweilig müde öde schnarch Smiley zzz
schnaubendes Gesicht|erleichtert gewonnen
schmollendes Gesicht|rot Rot angelaufener Smiley wütend
verärgertes Gesicht|ärgern böse Smiley verärgert Wut wütend zornig
Gesicht mit Symbolen über dem Mund|Ärger ärgern fluchen schimpfen Schimpfwort Smiley Symbole verdammt Wut wütend Zensur
grinsendes Gesicht mit Hörnern|böse Dämon Dämonin Fantasie grinsen Hörner lila Märchen Satan Smiley Teufel violett
wütendes Gesicht mit Hörnern|böse Dämon Dämonin Fantasie Fantasy Hörner Kobold lila Märchen Satan Teufel Teufelchen violett wütend
Totenkopf|Gesicht Knochen Märchen Schädel Tod tot yolo
Totenkopf mit gekreuzten Knochen|gekreuzt Gesicht Piratenflagge Schädel Tod tot
Kothaufen|Kot Mist
Clown-Gesicht|Clown Gesicht
Ungeheuer|Gesicht gruselig Japan japanisch Märchen Maske Monster Oger
Kobold|gemein Gesicht Japan japanisch Märchen Maske Monster Tengu Ungeheuer wütend
Gespenst|buh Fantasy Geist Gesicht gruselig Halloween Märchen Spuk Zunge
Außerirdischer|Alien All außerirdisch Außerirdische Fantasy Gesicht Märchen Monster UFO Weltraum Wesen
Computerspiel-Monster|Gesicht Monster UFO
Roboter|Gesicht Monster Robotergesicht Roboterkopf
grinsende Katze|Gesicht grinsen Katzengesicht lachen lol lustig Mund offen Smiley Tier
grinsende Katze mit lachenden Augen|Gesicht grinsen Katzengesicht lachen Smiley Tier
Katze mit Freudentränen|Freude Gesicht Katzengesicht lachen Smiley Tier Tränen
lachende Katze mit Herzen als Augen|Gesicht Herzaugen Katzengesicht lächeln lachen Liebe Smiley Tier verliebt
verwegen lächelnde Katze|Gesicht grinsen ironisch Katzengesicht lächeln lachen Smiley Tier
küssende Katze|Augen geschlossen Gesicht Katzengesicht Kuss Küsschen Küsse küssen rot Smiley Tier Wangen
erschöpfte Katze|Angst erschöpft Gesicht Katzengesicht Panik Schock schockiert Schrei schreien Smiley Tier überrascht
weinende Katze|Gesicht Katzengesicht Smiley Tier Träne traurig weinen
schmollende Katze|Gesicht Katzengesicht schmollen Schmollmund Smiley Tier verärgert
sich die Augen zuhaltendes Affengesicht|Affe böse Geheimnis gemein Geste nein omg sehen Tier verboten vergessen verstecken zuhalten
sich die Ohren zuhaltendes Affengesicht|Affe böse Geheimnis gemein Geste hören nein Tier verboten zuhalten zuhören
sich den Mund zuhaltendes Affengesicht|Affe böse Geheimnis gemein Geste Hand heimlich leise nein sagen sprechen still Tier ups verboten zuhalten
Liebesbrief|Brief Herz Liebe Post Siegel
Herz mit Pfeil|Liebe
Herz mit Schleife|Hochzeitstag Jahrestag Küsschen Küsse Liebe Valentinstag xoxo
funkelndes Herz|Aufregung funkeln Gefühl glitzern Liebe Morgen Nacht rosa xoxo
wachsendes Herz|Aufregung Gefühl Herzschlag Küsschen Küsse Liebe nervös Nervosität Puls wachsen xoxo
schlagendes Herz|Gefühl Herzschlag Liebe Puls pulsieren schlagen
kreisende Herzen|Emotion Gefühl Herz Hochzeitstag Jahrestag kreisen Liebe süß
zwei Herzen|Date Gefühl Herz Hochzeitstag Jahrestag Küsschen Küsse Liebe Rendezvous xoxo
Herzdekoration|Deko Emotion Gefühl Herz Liebe lila violett weiß
Herz als Ausrufezeichen|Satzzeichen
gebrochenes Herz|allein gebrochen Gefühl Herzschmerz Liebeskummer Schmerz traurig Trennung zerbrochen
Herz in Flammen|brennendes Leidenschaft Liebe
Herz mit Verband|Besserung genesen
rotes Herz|
pinkes Herz|gefallen gefällt Gefühl Liebe mag mögen niedlich pink rosa süß verliebt
oranges Herz|Liebe orange
gelbes Herz|Gefühl gelb herzlich Liebe
grünes Herz|Gefühl grün Liebe romantisch
blaues Herz|blau Gefühl Liebe romantisch
hellblaues Herz|aquamarin Emotion gefallen gefällt Gefühl hdl hellblau Liebe mag mögen niedlich süß türkis zyan
lila Herz|beste Gefühl hdl Liebe lilafarben violett
braunes Herz|braun
schwarzes Herz|böse schwarz
graues Herz|Emotion grau hdl Liebe schieferfarben silber silberfarben
weißes Herz|weiß
Kussabdruck|Gefühl Knutsch Kuss küssen Liebe Lippen Lippenstift romantisch sexy
100 Punkte|Punktestand volle Punktzahl
Ärger|Comic Wut
Zusammenstoß|Bombe Boom Comic explodieren Explosion kollidieren Kollision zusammenstoßen
schwindlig|benommen Benommenheit Comic Komet Stern Sterne Sternschnuppe
Schweißtropfen|Comic feucht nass Schweiß schwitzen trainieren Training Tropfen Wasser
Staubwolke|Comic rennen weglaufen
Loch|schwarz
Sprechblase mit drei Punkten|Comic Dialog Gespräch Unterhaltung
Auge in Sprechblase|Dialog reden sprechen Zeuge
Sprechblase links|Dialog reden sprechen Unterhaltung
Sprechblase für wütende Aussage rechts|wütend
Gedankenblase|Comic Nachdenken
Schlafen|Buchstaben Comic gähn langweilig müde Nickerchen öde Schlaf Schnarchen ZZZ
winkende Hand|auf Wiedersehen bis später ciao guten Tag hallo hey hi tschüs tschüss winken
erhobene Hand von hinten|erhoben erhobener Handrücken
Hand mit gespreizten Fingern|5 Finger fünf gespreizt
erhobene Hand|5 erhoben halt Handfläche high five schlag ein Stopp warte
vulkanischer Gruß|Finger grüßen Hand Hände spreizen
nach rechts weisende Hand|ausgestreckt ausstrecken Hände Händeschütteln reichen schütteln weisen
nach links weisende Hand|ausgestreckt ausstrecken Hände Händeschütteln reichen schütteln weisen
Hand mit Handfläche nach unten|abweisen fallen lassen fallenlassen Handgeste hau ab verscheuchen wegscheuchen wegschicken
Hand mit Handfläche nach oben|anbieten Angebot darbieten einladen entgegenstrecken Handgeste kommen locken reichen
nach links schiebende Hand|drücken Halt High 5 five Moment nein schieben Schluss Stopp warte mal warten
nach rechts schiebende Hand|drücken Halt High 5 five Moment nein schieben Schluss Stopp warte mal warten
OK-Zeichen|exzellent Finger genial Hand in Ordnung natürlich OK perfekt super
zusammengedrückte Finger|Bündelhand Fingerspitzen gehts noch Geste Hand Handgeste italienisch was zusammengedrückt zusammengelegt
Wenig-Geste|Betrag Finger gering Geste Hand klein Menge unbedeutend wenig winzig
Victory-Geste|Sieg V Victory
Hand mit gekreuzten Fingern|Finger gekreuzt
Hand mit gekreuztem Zeigefinger und Daumen|Finger Fingerherz gekreuzt Geld Handgeste Kosten teuer
Ich-liebe-dich-Geste|drei Finger Geste Hand hdl Liebe
Teufelsgruß|corna Finger Hand Heavy Hörner Mano cornuta Metal Metalhand Pommesgabel Rock Teufel yeah
Ruf-mich-an-Handzeichen|Anruf anrufen Hand ruf Shaka
nach links weisender Zeigefinger|Finger Handrückseite weisen zeigen
nach rechts weisender Zeigefinger|Finger Handrückseite weisen zeigen
nach oben weisender Zeigefinger von hinten|aufwärts Finger Handrücken Handrückseite hier hinauf melden rauf weisen zeigen
Mittelfinger|Finger Hand
nach unten weisender Zeigefinger|abwärts Finger Handrücken Handrückseite hinab hinunter runter weisen zeigen
nach oben weisender Zeigefinger von vorne|Finger Hand Handvorderseite hier melden weisen zeigen
auf Betrachter zeigender Zeigefinger|deuten du Finger Fingerzeig Hand Handgeste Sie stupsen zeigen
Daumen hoch|einverstanden Finger gut Hand in Ordnung jawohl klar klasse like nach oben ok super top
Daumen runter|Hand nach unten schlecht
erhobene Faust|erhoben Hand Kampf Solidarität
geballte Faust|absolut Bro geballt Hand korrekt zustimmen
Faust nach links|Hand
Faust nach rechts|Hand
klatschende Hände|applaudieren Applaus Beifall Gratulation großartig gut Hand Klatschen klatschend toll
zwei erhobene Handflächen|erhoben feiern Geste Hände hurra
Hände, die Herz bilden|<3 Finger Geste Händeherz Handgeste Handherz hdl Liebe
offene Hände|Jazz offen umarmen Umarmung
Handflächen nach oben|beten Gebet Hand Hände zusammen
Handschlag|Hände Händeschütteln Vereinbarung
zusammengelegte Handflächen|beten betend bitten danke danken Gebet gefaltet grüßen zusammengelegt
schreibende Hand|schreiben schreibend Stift
Nagellack|Kosmetik Maniküre Nagel Nagelpflege
Selfie|Smartphone
angespannter Bizeps|Arm Bodybuilder Bro Fitnessstudio Gewichtheben Muckies Muskeln stark Training
Armprothese|Arm Barrierefreiheit Prothese
Beinprothese|Barrierefreiheit Bein Prothese
Bein|Extremität Fuß gebeugtes Knie Gliedmaße Körperglied Körperteil Treten Tritt
Fuß|Füße Kick Knöchel Körperteil stampfen treten Tritt
Ohr|hören Körperteil
Ohr mit Hörgerät|Barrierefreiheit gehörlos Hilfsgerät Hörhilfe schwerhörig taub
Nase|Körperteil riechen
Gehirn|Hirn intelligent Intelligenz klug schlau
Herz (Organ)|Anatomie Herzschlag Körper Körperteil Mensch Organ Puls schlagen
Lunge|Atem atmen ausatmen einatmen Körper Körperteil Lungenflügel Mensch Organ
Zahn|perlweiß weiß Zahnarzt Zahnärztin Zähne
Knochen|Hund Hundeknochen Kauknochen Skelett
Augen|Auge Gesicht gucken schauen sehen
Auge|Blick Körper Körperteil schauen sehen
Zunge|ätsch hmm Körperteil lecken lecker mmh
Mund|Körperteil Kuss Lippen Lippenstift
auf Lippe beißen|Angst ängstlich besorgt flirten flirtend Kuss Lippenstift Mund nervös sexy unbehaglich Zähne
Baby|Gesicht jung Kind Kleinkind Locke
Kind|Enkelkind jung jünger munter strahlend
Junge|Enkelsohn Gesicht jung jünger Kind munter Sohn strahlend
Mädchen|Enkeltochter Gesicht jung jünger Kind munter strahlend Tochter
Person|erwachsen erwachsene Mensch
Person: blondes Haar|blond blondhaarig Gesicht Mensch
Mann|erwachsen Gesicht
Person: Bart|bärtig Schnurrbart
Mann: Bart|mit
Frau: Bart|mit
Mann: rotes Haar|erwachsen Gesicht
Mann: lockiges Haar|erwachsen Gesicht
Mann: weißes Haar|erwachsen Gesicht
Mann: Glatze|erwachsen Gesicht
Frau|erwachsen Gesicht
Frau: rotes Haar|erwachsen Gesicht
Person: rotes Haar|erwachsen erwachsene Mensch
Frau: lockiges Haar|erwachsen Gesicht
Person: lockiges Haar|erwachsen erwachsene Mensch
Frau: weißes Haar|erwachsen Gesicht
Person: weißes Haar|erwachsen erwachsene Mensch
Frau: Glatze|erwachsen Gesicht
Person: Glatze|erwachsen erwachsene Mensch
Frau: blond|blonde Gesicht Haar
Mann: blond|blonder Gesicht Haar
ältere Person|alt älter erwachsen Großeltern Mensch weise
älterer Mann|alt älter erwachsen Großeltern Großvater Mensch Opa Senior weise
ältere Frau|alt älter erwachsen Großeltern Großmutter Mensch Oma Seniorin weise
missmutige Person|frustriert Gesicht missmutig runzeln stirnrunzelnd unzufrieden verärgert
missmutiger Mann|frustriert Gesicht missmutig runzeln stirnrunzelnd unzufrieden verärgert
missmutige Frau|frustriert Gesicht missmutig runzeln stirnrunzelnd unzufrieden verärgert
schmollende Person|eingeschnappt enttäuscht jammerd jammern schmollen schmollend verärgert
schmollender Mann|eingeschnappt enttäuscht jammerd jammern schmollen schmollend verärgert
schmollende Frau|eingeschnappt enttäuscht jammerd jammern schmollen schmollend verärgert
Person mit überkreuzten Armen|Arme Gesicht NEIN nicht überkreuzt verbieten verboten
Mann mit überkreuzten Armen|Arme Gesicht NEIN nicht überkreuzt verbieten verboten
Frau mit überkreuzten Armen|Arme Gesicht
Person mit Händen auf dem Kopf|Geste Hände oje OK omg über Übung
Mann mit Händen auf dem Kopf|Geste Hände oje OK omg über Übung
Frau mit Händen auf dem Kopf|Geste Hände oje OK omg über Übung
Infoschalter-Mitarbeiter(in)|abgekippt beleidigen Gerüchte Geste Hand Klatsch klatschen Person Sarkasmus sarkastisch Tratsch tratschen
Infoschalter-Mitarbeiter|abgekippt beleidigen Gerüchte Geste Hand Klatsch klatschen Mann Sarkasmus sarkastisch Tratsch tratschen
Infoschalter-Mitarbeiterin|Auskunft Frau Informationen
Person mit erhobenem Arm|aufzeigen drankommen drannehmen Frage Geste Hand heben hier ich sich melden wissen
Mann mit erhobenem Arm|aufzeigen drankommen drannehmen Frage Geste Hand heben hier ich sich melden wissen
Frau mit erhobenem Arm|aufzeigen drankommen drannehmen Frage Geste Hand heben hier ich sich melden wissen
gehörlose Person|Barrierefreiheit gehörlos hören Ohr schwerhörig taub
gehörloser Mann|gehörlos taub
gehörlose Frau|gehörlos taub
sich verbeugende Person|Bedauern bitten Demut Entschuldigung Geste Kniefall Meditation meditieren sorry unterwerfen verbeugen Verzeihung
sich verbeugender Mann|Demut verbeugen
sich verbeugende Frau|Bedauern bitten Demut Entschuldigung Geste Kniefall Meditation meditieren sorry unterwerfen verbeugen Verzeihung
sich an den Kopf fassende Person|fassen frustriert genervt Gesicht oh nein OMG unfassbar unglaublich verzweifelt
sich an den Kopf fassender Mann|fassen frustriert genervt Gesicht oh nein OMG unfassbar unglaublich verzweifelt
sich an den Kopf fassende Frau|fassen frustriert genervt Gesicht oh nein OMG unfassbar unglaublich verzweifelt
schulterzuckende Person|egal gleichgültig keine Ahnung Schultern zucken schulterzuckend weiß nicht Zweifel
schulterzuckender Mann|egal gleichgültig keine Ahnung Schultern zucken schulterzuckend weiß nicht Zweifel
schulterzuckende Frau|egal gleichgültig keine Ahnung Schultern zucken schulterzuckend weiß nicht Zweifel
Arzt/Ärztin|Arztkittel Doktor(in)
Arzt|Arztkittel Doktor Krankenpfleger Pfleger
Ärztin|Arztkittel Doktor Krankenschwester Pflegerin
Student(in)|Absolvent(in) Doktorhut Uni
Student|Absolvent Diplom Doktorhut Uni
Studentin|Abschluss Absolventin Diplom Doktorhut Uni
Lehrer(in)|Dozent(in) Professor(in)
Lehrer|Dozent Mann Professor Tafel
Lehrerin|Dozentin Frau Professorin
Richter(in)|Waage
Richter|Gerechtigkeit Mann Recht
Richterin|Frau Gerechtigkeit Recht
Bauer/Bäuerin|Farmer(in) Gärtner(in) Landwirt(in)
Bauer|Ähre Farmer Gärtner Landwirt Rancher
Bäuerin|Ähre Farmerin Gärtnerin Landwirtin
Koch/Köchin|Kochen
Koch|Kochen Restaurant
Köchin|kochen
Mechaniker(in)|Elektriker(in) Klempner(in)
Mechaniker|Elektriker Handwerker Klempner Mann
Mechanikerin|Elektrikerin Frau Handwerkerin Klempnerin
Fabrikarbeiter(in)|Arbeiter(in) Fabrik industriell Montage
Fabrikarbeiter|Fabrik Helm
Fabrikarbeiterin|Fabrik Frau Helm
Büroangestellte(r)|Architekt(in) Business Manager(in) Schlips und Kragen
Büroangestellter|Angestellter Büro Manager Mann
Büroangestellte|Angestellte Büro Frau Managerin Mangerin
Wissenschaftler(in)|Forscher(in) Labor
Wissenschaftler|Chemie Forscher Labor
Wissenschaftlerin|Forscherin Frau Labor
IT-Experte/IT-Expertin|Bildschirm Computer Entwickler(in)
IT-Experte|Arbeit Bildschirm Büro Computer Entwickler Mann Office
IT-Expertin|Arbeit Bildschirm Büro Computer Entwickler Entwicklerin Frau Laptop Office
Sänger(in)|Entertainer(in) Rock Star
Sänger|Mann Mikrofon Popstar Schauspieler
Sängerin|Frau Mikrofon Popstar Schauspielerin
Künstler(in)|Farbpalette Maler(in)
Künstler|Farbpalette Maler Mann
Künstlerin|Farbpalette Frau Malerin
Pilot(in)|Flugzeug
Pilot|Flugzeug Mann
Pilotin|Flieger Flugzeug Frau
Astronaut(in)|Raumfahrt Weltraum
Astronaut|Mann Raumfahrt Weltraum
Astronautin|Frau Raumfahrt Weltraum
Feuerwehrmann/-frau|Feuerwehrhelm
Feuerwehrmann|Feuerwehr Feuerwehrhelm Mann
Feuerwehrfrau|Feuerwehrhelm Frau
Polizist(in)|Beruf festnehmen Gesetzeshüter Gesicht Person Polizei Polizist Polizistin Uniform verhaften
Polizist|Mann Polizei
Polizistin|Beruf festnehmen Frau Gesetzeshüterin Person Polizei Uniform verhaften
Detektiv(in)|Detektiv Lupe Sherlock Spion
Detektiv|Mann Spion
Detektivin|Frau Spionage Spionin
Wache|Bärenfellmütze Buckingham Palace Gesicht London Wachfrau Wachmann Wachsoldat Wachsoldatin Wächter
Wachsoldat|Buckingham Palace Wache
Wachsoldatin|Buckingham Palace Guard Helm London Palast Wache Wächter
Ninja|Ausdauer Geheimmission Kämpfer Killer Krieger Kunoichi Mörder Person Shinobi Soldat vermummt
Bauarbeiter(in)|Arbeit Bau Bauarbeiter Bauarbeiterin Beruf Gesicht Helm Person Schutzhelm umbauen
Bauarbeiter|Baustelle Helm
Bauarbeiterin|Bauarbeiter Baustelle Frau Helm Mann
Person mit Krone|adelig König Königin königlich königliche Hoheit Krönung Monarch Monarchin Prinz Prinzessin
Prinz|Krone
Prinzessin|Gesicht Krone Märchen
Person mit Turban|Bart Dreitagebart
Mann mit Turban|Gesicht
Frau mit Turban|Gesicht
Mann mit chinesischem Hut|China chinesisch Gesicht Kappe Mütze Person
Frau mit Kopftuch|Hidschab Hijab Mantilla Person Tichel Tuch
Person im Smoking|Anzug Bräutigam formell Mann vornehm
Mann im Smoking|
Frau im Smoking|
Person mit Schleier|Braut Gesicht Hochzeit
Mann mit Schleier|
Frau mit Schleier|
schwangere Frau|schwanger
schwangerer Mann|aufgebläht Bauch dick Person schwanger überfressen zu viel gegessen
schwangere Person|aufgebläht Bauch dick dicker schwanger Schwangerschaft überfressen zu viel gegessen
Stillen|Baby Brust Frau Person
Frau, die Baby die Flasche gibt|Eltern geben gebende füttern Mama Milch Mutter Neugeborenes Person Säugling
Mann, der Baby die Flasche gibt|geben gebender füttern
Person, die Baby die Flasche gibt|geben gebende
Putte|Engel Gesicht Kind Märchen
Weihnachtsmann|Weihnachten
Weihnachtsfrau|Weihnachten
Weihnachtsperson|Gesicht mit Hut Person Santa Claus Weihnachten Weihnachtsfrau Weihnachtshut Weihnachtsmann Weihnachtsmütze
Superheld(in)|Held Person Superheld Superheldin Superkraft Superkräfte Superman Übermensch Umhang
Superheld|Held
Heldin|Superheldin
Bösewicht|böse Bösewichtin Krimineller Person Schurke Schurkin Superkräfte Superschurke Superschurkin Verbrecher
männlicher Bösewicht|böse
weiblicher Bösewicht|böse
Magier(in)|Hexe Hexenmeister Magier Magiker Person Zauberer Zauberin zaubern Zauberspruch Zauberstab
Magier|Hexenmeister Zauberer
Magierin|Hexe Zauberin
Märchenfee|Elf Elfe Fantasy Fee Flügel geflügelt Märchen mystisch Person Wesen
männliche Fee|Oberon Puck Zauberer
Fee|Titania
Vampir|Blutsauger Dracula Halloween Person Reißzähne untot Untoter Zähne
männlicher Vampir|Dracula Untoter
weiblicher Vampir|Untoter
Wassermensch|Märchen Meerjungfrau Meermann Nixe Person Sirene Wasserfrau Wassermann
Wassermann|Triton
Meerjungfrau|Nixe Wasserfrau
Elf(e)|Elbe Elben Elbin Elf Elfe Fantasy Herr der Ringe Magie magisch Person
Elf|Alb Elbe magisch
Elfe|Elbin magisch
Flaschengeist|Aladdin Aladin Dschinn Lampe Person Wunderlampe Wünsche
männlicher Flaschengeist|Dschinn
weiblicher Flaschengeist|Dschinn
Zombie|Apokalypse Halloween Horror Person untot Untoter Walking Dead wandelnder Toter
männlicher Zombie|Untoter wandelnder Toter
weiblicher Zombie|Untote wandelnde Tote
Troll|Fantasy gruslig Kobold Märchen Monster Ork Ungeheuer
Person, die eine Kopfmassage bekommt|Behandlung entspannen Kopfschmerzen Massage Migräne Salon Spa Therapie
Mann, der eine Kopfmassage bekommt|entspannen Kopfschmerzen Massage Salon
Frau, die eine Kopfmassage bekommt|Behandlung entspannen entspannend Gesicht Kopf Kopfschmerzen Kopfweh lindern Massage relaxen Salon Spa Therapie Verspannung
Person beim Haareschneiden|Friseur Friseurin Friseuse Frisör Frisörin Frisur Haare Haarschnitt Schere
Mann beim Haareschneiden|Friseur Frisur Haarschnitt Salon Schere
Frau beim Haareschneiden|Friseur Haarschnitt Schere
Fußgänger(in)|Fußgänger Fußgängerin gehen gehend Person schlendern schlurfen wandern
Fußgänger|gehen Mann Spaziergang
Fußgängerin|Frau gehen Gehen Schlendern Spazieren Spaziergang
Fußgänger(in): nach rechts|Fußgänger Fußgängerin gehen gehend Person schlendern schlurfen wandern
Fußgängerin: nach rechts|Frau gehen Gehen Schlendern Spazieren Spaziergang
Fußgänger: nach rechts|gehen Mann Spaziergang
stehende Person|Mensch Stand stehen
stehender Mann|stehen
stehende Frau|stehen
kniende Person|Fersensitz knien kniend Meditation meditieren Mensch Seiza Zazen
kniender Mann|kniend
kniende Frau|kniend
kniende Person: nach rechts|Fersensitz knien kniend Meditation meditieren Mensch Seiza Zazen
kniende Frau: nach rechts|kniend
kniender Mann: nach rechts|kniend
Person mit Langstock|Barrierefreiheit blind Blindenstock
Person mit Langstock: nach rechts|Barrierefreiheit blind Blindenstock
Mann mit Langstock|Barrierefreiheit Behinderung blind Blindenstock Gehstock Mensch Person sehbehindert
Mann mit Langstock: nach rechts|Barrierefreiheit Behinderung blind Blindenstock Gehstock Mensch Person sehbehindert
Frau mit Langstock|Barrierefreiheit Behinderung blind Blindenstock Gehstock Mensch Person
Frau mit Langstock: nach rechts|Barrierefreiheit Behinderung blind Blindenstock Gehstock Mensch Person
Person in elektrischem Rollstuhl|Barrierefreiheit
Person in elektrischem Rollstuhl: nach rechts|Barrierefreiheit
Mann in elektrischem Rollstuhl|Barrierefreiheit Behinderung Mensch Person
Mann in elektrischem Rollstuhl: nach rechts|Barrierefreiheit Behinderung Mensch Person
Frau in elektrischem Rollstuhl|Barrierefreiheit Behinderung Mensch Person
Frau in elektrischem Rollstuhl: nach rechts|Barrierefreiheit Behinderung Mensch Person
Person in manuellem Rollstuhl|Barrierefreiheit
Person in manuellem Rollstuhl: nach rechts|Barrierefreiheit
Mann in manuellem Rollstuhl|Barrierefreiheit Behinderung Mensch Person
Mann in manuellem Rollstuhl: nach rechts|Barrierefreiheit Behinderung Mensch Person
Frau in manuellem Rollstuhl|Barrierefreiheit Behinderung Mensch Person
Frau in manuellem Rollstuhl: nach rechts|Barrierefreiheit Behinderung Mensch Person
laufende Person|eilig joggen laufen Laufen Läufer Läuferin Marathon rennen schnell Sport
laufender Mann|joggen Jogger laufen Marathon
laufende Frau|Athlet Athletin joggen Joggerin laufen Laufen Läufer Läuferin Marathon rennen Renner Rennerin rennt schell
laufende Person: nach rechts|eilig joggen laufen Laufen Läufer Läuferin Marathon rennen schnell Sport
laufende Frau: nach rechts|Athlet Athletin joggen Joggerin laufen Laufen Läufer Läuferin Marathon rennen Renner Rennerin rennt schell
laufender Mann: nach rechts|joggen Jogger laufen Marathon
tanzende Frau|elegant festlich Flair Flamenco Salsa Schwung Tango Tanz Tanzen Tänzerin
tanzender Mann|elegant festlich Flair Flamenco Salsa Schwung Tango Tanz Tanzen Tänzer
schwebender Mann im Anzug|geschäftlich
Personen mit Hasenohren|Bunny Bunnys doppelt Leute Party Person seelenverwandt Tanzen Tänzerinnen Zwillinge
Männer mit Hasenohren|Bunnys Party tanzen Zwillinge
Frauen mit Hasenohren|Bunnys Party
Person in Dampfsauna|abschalten Dampfbad entspannen Frau luxuriös Relaxen Sauna Spa
Mann in Dampfsauna|Sauna
Frau in Dampfsauna|Sauna
Bergsteiger(in)|Bergsteiger Fels Kletterer klettern Person Sport
Bergsteiger|
Bergsteigerin|Bergsteiger
Fechter(in)|fechten Fechter Schwert Sport
Pferderennen|Jockey auf Pferd schnell Sport um die Wette wetten
Skifahrer(in)|Schnee Ski Skifahrer Skifahrerin Sport
Snowboarder(in)|Snowboard Snowboarden Snowboarder Snowboarderin Sport
Golfer(in)|Abschlagplatz Golf Golfer Golferin Golfspieler Golfspielerin Person Sport Sportler Sportlerin
Golfer|Golf golfen Golfspieler Mann
Golferin|Frau Golf golfen Golfspielerin
Surfer(in)|Person Sport Surfboard Surfbrett Surfen Surfer Surferin Wassersport Wellenreiten Wellenreiter Wellenreiterin
Surfer|Mann Wellenreiten
Surferin|Frau Sport Strand Surf Surfbrett Wellen Wellenreiten
Person im Ruderboot|Angeln Boot Kanu Paddel Rudern Sport
Mann im Ruderboot|Boot rudern
Frau im Ruderboot|Boot Bootfahrerin Ruder Ruderin rudern Rudern See
Schwimmer(in)|Kraulen Person Pool Schwimmbecken Schwimmen Schwimmer Schwimmerin Sport Triathlon Wasser
Schwimmer|kraulen Pool Schwimmbad schwimmen
Schwimmerin|Frau kraulen Pool Schwimmbad schwimmen Sport
Person mit Ball|Basketball Basketballer Basketballspieler Basketballspielerin Dribbeln Sport Sportler Sportlerin
Mann mit Ball|Ballsport Handball
Frau mit Ball|Ballsport Basketball Basketballspieler Handball Sport
Gewichtheber(in)|Gewicht Gewichtheber Gewichtheberin Hantel Muskeln Person schwer Sport stark Training
Gewichtheber|Gewicht heben Mann
Gewichtheberin|Frau Gewicht heben Gewichte Gewichteheberin
Radfahrer(in)|Fahrrad Person Rad radeln Radfahren Radfahrer Radfahrerin Sport Tour de France
Radfahrer|Fahrrad Mann Rad
Radfahrerin|Fahrrad Fahrradfahrerin Frau Frauen Rad Radeln Radlerin
Mountainbiker(in)|Fahrrad Mountainbiker Mountainbikerin Mountainbiking Person Rad Radfahren Radfahrer Radfahrerin Sport Tour de France
Mountainbiker|Fahrrad Mann Mountainbike Rad
Mountainbikerin|Fahrrad Fahrradfahrerin Frau Mountain Bike Bikerin Mountainbike Rad radeln Radfahrerin Sport
Rad schlagende Person|Akrobatik Bodenturnen Gymnastik schlagen Radschlag Sport Turner Turnerin
Rad schlagender Mann|Akrobatik Bodenturnen Gymnastik Person schlagen Radschlag Sport Turner
Rad schlagende Frau|Akrobatik Bodenturnen Gymnastik Person schlagen Radschlag Sport Turnerin
Ringer(in)|Catchen Catcher Person ringen Ringer Ringkampf Sport Sportler Wrestler Wrestling
ringende Männer|Catchen Catcher ringen Ringer Ringkampf Sport Wrestler Wrestling
ringende Frauen|catchen Catcherin Person ringen Ringer Ringerin Ringkampf Sport Wrestlerin Wrestling
Wasserballspieler(in)|Person Schwimmsport Sport Sportler Sportlerin Wasser Wasserball Wasserballspieler Wasserballspielerin Wassersport
Wasserballspieler|Mann Person Schwimmsport Sport Sportler Wasser Wasserball Wassersport
Wasserballspielerin|Ballspiele Frau Person Schwimmsport Sport Sportlerin Wasser Wasserball Wassersport
Handballspieler(in)|Handball Handballer Handballerin Handballspieler Handballspielerin Person schleudern Sport Sportler werfen
Handballspieler|Handball Mann Sport
Handballspielerin|Frau Handball Handballerin Person schleudern Sport Sportlerin werfen
Jongleur(in)|Artist Artistin geschickt Jongleur Jongleurin Jongleuse jonglieren Multitasking Person Zirkus
Jongleur|Artist Entertainer geschickt jonglieren Jonglieren Mann Multitasking Person Unterhalter Zirkus
Jongleurin|Frau geschickt jonglieren Jonglieren multitasking Multitasking
Person im Lotossitz|burmesischer Sitz Frau Lotussitz Meditation in Schneidersitz Yoga Zen
Mann im Lotossitz|Meditation Yoga
Frau im Lotossitz|Meditation Yoga
badende Person|Bad baden Badewanne Badezimmer Dusche entspannen
im Bett liegende Person|gute Nacht Heia müde Nachtruhe schlaf schön schlafen zzz
sich an den Händen haltende Personen|Händchen halten Hände Menschen Paar Pärchen
Händchen haltende Frauen|halten Paar Pärchen aus Frau und
Mann und Frau halten Hände|Händchen Paar Pärchen aus
Händchen haltende Männer|halten Paar Pärchen aus Mann und Zwillinge
sich küssendes Paar|Frau Herz Kuss küssen Mann
sich küssendes Paar: Frau, Mann|Herz Kuss küssen
sich küssendes Paar: Mann, Mann|Frau Herz Kuss küssen
sich küssendes Paar: Frau, Frau|Herz Kuss küssen Mann
Liebespaar|Frau Herz Liebe Mann Paar
Liebespaar: Frau, Mann|Herz Liebe Paar
Liebespaar: Mann, Mann|Frau Herz Liebe Paar
Liebespaar: Frau, Frau|Herz Liebe Mann Paar
Familie: Mann, Frau und Junge|Kind Mutter Vater
Familie: Mann, Frau und Mädchen|Junge Kind Mutter Vater
Familie: Mann, Frau, Mädchen und Junge|Kind Mutter Vater
Familie: Mann, Frau, Junge und Junge|Kind Mutter Vater
Familie: Mann, Frau, Mädchen und Mädchen|Junge Kind Mutter Vater
Familie: Mann, Mann und Junge|Kind Mutter Vater
Familie: Mann, Mann und Mädchen|Junge Kind Mutter Vater
Familie: Mann, Mann, Mädchen und Junge|Kind Mutter Vater
Familie: Mann, Mann, Junge und Junge|Kind Mutter Vater
Familie: Mann, Mann, Mädchen und Mädchen|Junge Kind Mutter Vater
Familie: Frau, Frau und Junge|Kind Mutter Vater
Familie: Frau, Frau und Mädchen|Junge Kind Mutter Vater
Familie: Frau, Frau, Mädchen und Junge|Kind Mutter Vater
Familie: Frau, Frau, Junge und Junge|Kind Mutter Vater
Familie: Frau, Frau, Mädchen und Mädchen|Junge Kind Mutter Vater
Familie: Mann, Junge|Kind Mutter Vater
Familie: Mann, Junge und Junge|Kind Mutter Vater
Familie: Mann, Mädchen|Junge Kind Mutter Vater
Familie: Mann, Mädchen und Junge|Kind Mutter Vater
Familie: Mann, Mädchen und Mädchen|Junge Kind Mutter Vater
Familie: Frau, Junge|Kind Mutter Vater
Familie: Frau, Junge und Junge|Kind Mutter Vater
Familie: Frau, Mädchen|Junge Kind Mutter Vater
Familie: Frau, Mädchen und Junge|Kind Mutter Vater
Familie: Frau, Mädchen und Mädchen|Junge Kind Mutter Vater
sprechender Kopf|Gesicht Silhouette sprechen sprechend Sprechende Person
Silhouette einer Büste|Person
Silhouette mehrerer Büsten|Personen
sich umarmende Personen|Abschied Danke drücken Drücker Freundschaft Hallo Liebe Tschüss Umarmung
Familie|Junge Kind Mutter Vater
Familie: 2 Erwachsene, 1 Kind|Erwachsener
Familie: 2 Erwachsene, 2 Kinder|Erwachsener Kind
Familie: 1 Erwachsene(r), 1 Kind|Erwachsene Erwachsener
Familie: 1 Erwachsene(r), 2 Kinder|Erwachsene Erwachsener Kind
Fußabdrücke|Abdruck auf dem Weg Fuß Fußabdruck
Affengesicht|Affe Banane Dschungel Gesicht Tier Zoo
Affe|Tier
Gorilla|Affe Gesicht Tier
Orang-Utan|Affe Tier
Hundegesicht|Gesicht Hund Tier treu Wau wuff
Hund|Haustier Tier wau wuff
Blindenhund|Barrierefreiheit Behinderung blind Hund sehbehindert Tier
Assistenzhund|Assistenz Barrierefreiheit Behinderung Hund Tier
Pudel|Hund Tier
Wolf|Gesicht Tier Wolfsgesicht
Fuchs|Fuchsgesicht Gesicht Tier
Waschbär|klug neugierig schlau Tier
Katzengesicht|Gesicht Katze Miau Miez Miezekatze Tier
Katze|Haustier miau Tier
schwarze Katze|Kater miau Pech schwarz schwarzer Tier Unglück
Löwe|Gesicht Löwengesicht Sternzeichen Tier Tierkreis
Tigergesicht|Gesicht Raubkatze Tier Tiger
Tiger|Tier
Leopard|gepunktet Punkte Raubkatze Raubtier Tier Zoo
Pferdegesicht|Gesicht Pferd Pferdekopf Tier
Elch|Geweih Säugetier Tier
Esel|austreten Dickschädel Dummkopf Maultier Säugetier störrisch stur Tier
Pferd|Rennen Rennpferd Tier
Einhorn|Einhorngesicht Gesicht
Zebra|streifen Streifen tier
Hirsch|Gesicht Tier
Bison|Büffel Herde Ochse Tier Wisent
Kuhgesicht|Gesicht Kuh Tier
Ochse|Kuh Sternzeichen Stier Tier Tierkreis
Wasserbüffel|Büffel Tier Wasser
Kuh|Bauernhof muh Tier
Schweinegesicht|Gesicht Schwein Tier
Schwein|Bauernhof Sau Tier
Wildschwein|Eber Schwein Tier
Schweinerüssel|Nase Schwein Tier
Widder|Schaf Sternzeichen Tierkreis
Schaf|Bock mäh Tier Widder Wolle
Ziege|Steinbock Sternzeichen Tier Tierkreis
Dromedar|einhöckrig Kamel Tier Wüste
Kamel|Tier Wüste zweihöckrig
Lama|Alpaca Alpaka Anden Kamel Tier Vicuña Wolle
Giraffe|flecken Flecken tier
Elefant|Tier
Mammut|Aussterben groß Natur Stoßzahn Tier wollig
Nashorn|Rhinozeros Tier
Nilpferd|Flusspferd Hippo Tier
Mäusegesicht|Gesicht Maus Mausgesicht Nagetier Tier
Maus|Nage Tier
Ratte|Nagetier Tier
Hamster|Gesicht Hamstergesicht Tier
Hasengesicht|Gesicht Hase Kaninchen Karnickel Langohr Mümmelmann Nager Nagetier Tier
Hase|Kaninchen Karnickel Mümmelmann Nagetier Tier
Streifenhörnchen|Tier
Biber|Biberschwanz Biberzahn Damm Natur Otter Tier
Igel|stachelig stacheln tier
Fledermaus|Tier Vampir
Bär|Bärengesicht Gesicht Tier
Eisbär|Arktis Nordpol weiß
Koala|Koalabär Koalagesicht Tier
Panda|Gesicht Pandabär Pandagesicht Tier
Faultier|faul langsam Tier träge
Otter|fischen Tier verspielt
Stinktier|Skunk stinken Tier
Känguru|Australien Beuteltier Down Under hüpfen Hüpfen Quokka Skippy springen Tier Wallaby
Dachs|Dachse Frechdachs Honigdachs Ratel Tier
Tatzenabdrücke|Abdruck Tatzen Tier
Truthahn|Geflügel Pute Thanksgiving
Huhn|Geflügel Henne Tier Tierkopf
Hahn|Tier
schlüpfendes Küken|Ei in Eierschale Piep schlüpfen Tier Vogel
Küken|Kükenkopf Tier
Küken von vorne|Geflügel in Frontansicht Tier
Vogel|Papagei Taube Tier Vogelkopf
Pinguin|Pinguinkopf Tier Vogel
Taube|fliegen Friede Frieden Friedenstaube Vogel
Adler|Tier Vogel
Ente|Tier Vogel
Schwan|hässliches Entlein Tier Vogel
Eule|Raubvogel Tier Uhu Vogel weise
Dodo|Aussterben Dronte groß Mauritius Natur Tier Vogel
Feder|federleicht Federn fliegen Gefieder leicht Vogelfeder
Flamingo|bunt farbenfroh rosa Tier Tropen tropisch Vogel
Pfau|bunt stolz stolzieren Tier Vogel
Papagei|ausplaudern Pirat plappern sprechen Tier Vogel Wiederholen
Flügel|Engel Engelsflügel Federn fliegen Flug himmlisch Mythologie Vogel
schwarzer Vogel|Amsel krächzen Krähe Rabe Schnabel schwarz Tier
Gans|blöd dumm dumme Gänserich Ganter Geflügel schnattern Tier Vogel
Phönix|Asche Fabelwesen Fantasy Feuer Feuervogel Reinkarnation Tier Vogel Wiedergeburt
Frosch|Froschgesicht Gesicht grün quak Tier
Krokodil|Reptil Schnappi Tier
Schildkröte|Tier
Eidechse|Reptil
Schlange|Schlangenträger Sternzeichen Tier Tierkreis
Drachengesicht|Drache Gesicht Märchen Tier
Drache|chinesisch Neujahr Märchen Tier
Sauropode|Brachiosaurus Brontosaurus Dino Dinosaurier Diplodocus Saurier
T-Rex|Dino dinosaurier Dinosaurier saurier Saurier tree Tyrannosaurus Rex
blasender Wal|Meer Ozean Tier
Wal|Ozean Tier
Delfin|Meer Ozean Strand Tier
Seehund|Meer Ozean Robbe Seelöwe Tier
Fisch|Aquarium Fische Meehr Sternzeichen Tier Tierkreis
Tropenfisch|Fisch Tier
Kugelfisch|Fisch kugelrund Meer Tier
Hai|Fisch Haifisch Meer Tier
Oktopus|Krake Meer Tier Tintenfisch
Schneckenhaus|Muschel Strand Tier
Koralle|Great Barrier Reef Klimawandel Korallenriff Meer Ozean Riff Tier
Qualle|autsch brennen Gallert Glibber Meer Meeresbewohner Meerestier Nesseltier Ozean Tentakeln
Schnecke|langsam Tier
Schmetterling|Insekt schön
Raupe|gefräßig Insekt Tier
Ameise|Insekt Tier
Biene|Honig Honigbiene Hummel Insekt Maja Natur Summ Tier
Käfer|Insekt Krabbeltier Minzkäfer Tier Wanze
Marienkäfer|Glückskäfer Insekt Käfer krabbel Punkte Tier
Grille|grashüpfer Heuschrecke insekt tier zikade
Kakerlake|Insekt Käfer krabbeln Krabbeltier Küchenschabe La Cucaracha Schabe Tier
Spinne|Insekt Tier
Spinnennetz|Netz Spinne
Skorpion|Horoskop Sternzeichen Tierkreis
Mücke|Biss Fieber Insekt Insektenbiss Insektenstich Krankheit Malaria Moskito Schnake Stechmücke Stich Tier Virus
Fliege|fliegen Insekt Krankheit Made Mücke Plage Schmeißfliege Tier verwesen
Wurm|Insekt Natur Parasit Regenwurm Ringelwurm Tier
Mikrobe|Amöbe Amöben Bakterie Bakterien Einzeller Medizin Virus Wissenschaft
Blumenstrauß|Blumen Bouquet
Kirschblüte|Blume Blüte Kirsche Pflanze
Blumenstempel|Blume
Lotusblüte|Blume Buddhismus Erleuchtung Gleichmut Hinduismus Liebe Lotosblume Pflanze Reinheit Ruhe Schönheit
Rosette|Pflanze
Rose|Blume Blüte Pflanze
welke Blume|am sterben sterbend verwelkt welk welkende
Hibiskus|Blume Blüte Pflanze Rosa
Sonnenblume|Blume Blüte Pflanze Sonne
gelbe Blüte|Blume Pflanze
Tulpe|Blume Blüte Pflanze
Hyazinthe|blaue Wiesenlupine blühen Blume Blüte Frühling Lavendel lila Löwenmaul Lupine Pflanze violett
Spross|junge Pflanze
Topfpflanze|Dekor Grünpflanze Haus Pflanze pflegen wachsen Zimmerpflanze
Nadelbaum|Baum Pflanze Tannenbaum
Laubbaum|Baum Blätter grün Laub Pflanze Wald
Palme|Baum Kokusnuss Oase Pflanze Strand Tropen
Kaktus|Dürre Natur Pflanze Trockenzeit Wüste
Reisähre|Ähre Pflanze Reis Reispflanze
Kräuter|Blätter Pflanze
Kleeblatt|grün Pflanze
Glücksklee|Blatt Glück Klee Kleeblatt Pflanze Silverster vier vierblättrig Vierblättriges
Ahornblatt|Ahorn Blatt Herbst Laub Pflanze
Laub|Blatt Blätter Fallendes Herbst Pflanze
Blätter im Wind|Blatt Laub Pflanze
leeres Nest|Heim Nestbau nisten Vogelnest Zuhause
Nest mit Eiern|Heim blauen Nestbau nisten Vogelnest Zuhause
Fliegenpilz|giftig Pilz
Trauben|Frucht Obst Traube Wein
Honigmelone|cantaloupe Frucht Melone Obst
Wassermelone|Frucht Melone Obst Wasser
Mandarine|Apfelsine Frucht Obst Orange Vitamin
Zitrone|Frucht Obst sauer Zitrusfrucht
Limette|Cocktail Essen Frucht Obst Saft sauer Tequila tropisch Zitrusfrucht
Banane|Frucht Obst Schale
Ananas|Frucht Obst
Mango|Essen Frucht Früchte Obst Shaker tropisch
roter Apfel|Frucht Obst rot
grüner Apfel|Frucht gesund grün Obst
Birne|Frucht Obst
Pfirsich|Frucht Obst
Kirschen|Frucht Kirsche Obst
Erdbeere|Beere Essen Frucht Obst
Blaubeeren|Beere blau Blaubeere Essen Frucht Heidelbeere Heidelbeeren Lebensmittel Nahrung Obst
Kiwi|Frucht Obst
Tomate|Essen Gemüse Obst
Olive|Essen grün Lebensmittel Nahrung Olivenöl Olivenzweig Zweig
Kokosnuss|Colada Essen Frucht Palme Piña
Avocado|Essen Frucht
Aubergine|Gemüse
Kartoffel|Essen Gemüse
Karotte|Gemüse Möhre Mohrrübe
Maiskolben|Gemüse Mais
Peperoni|Chili Paprika Pfeffer Pflanze scharf
Paprika|Essen Gemüse Gemüsepaprika grün Lebensmittel Nahrung Peperoni
Gurke|Essen Gemüse Scheiben
Blattgemüse|blattgrün Essen Gemüse Grünkohl Grünzeug Kohl Kraut Mangold Pak Choi Pok Salat Salatblatt Spinat
Brokkoli|Broccoli essen Gemüse Gemüsekohl Kohl
Knoblauch|Essen Geschmack Lebensmittel Nahrung Würze Zutat
Zwiebel|Essen Geschmack Gewürz Lebensmittel Nahrung Würze
Erdnuss|Essen
Bohnen|Bohne Essen Gemüse Hülsenfrucht Kidney-Bohne Kidneybohne Lebensmittel
Kastanie|Marone
Ingwer|gesund Gewürz Ginger Ale Ingwerbier scharf Wurzel würzig
Erbsenschote|Bohne Edamame Erbse Erbsen Essen Gemüse Hülsenfrucht Hülsenfrüchte Schote
brauner Pilz|braun Essen Fungus Gemüse Lebensmittel Natur Pflanze Wald
Brot|Brotlaib Essen Kohlenhydrate Laib Toast Weißbrot Weizen
Croissant|Corissant französisch Frühstück Frühstückshörnchen
Baguette|Brot französisch Frühstück
Fladenbrot|Arepa Brot Essen Lavasch Lebensmittel Naan Nahrung Pita
Brezel|brezen brezn essen gedreht oktoberfest
Bagel|Bäckerei Backwaren Brötchen Essen Frühstück Pausenbrot
Pfannkuchen|Crepe Eierpfannkuchen Essen
Waffel|Essen Lebensmittel Nahrung mit Butter
Käsestück|Käse
Fleischhachse|Fleisch Knochen Restaurant
Hähnchenschenkel|Fleisch Geflügel Hühnerbein Restaurant
Fleischstück|essen Fleisch Kotelett Lammkotelett rot Schnitzel Schweinekotelett Steak
Bacon|Essen Frühstücksspeck Speck Speckstreifen
Hamburger|Burger Fast Food Restaurant
Pommes frites|Fritten
Pizza|Pizzastück Pizzeria
Hotdog|Essen Frankfurter Hot Dog Wurst Würstchen
Sandwich|brot Brot essen
Taco|Essen mexikanisch
Burrito|essen mexikanisch
Tamale|Burrito eingewickelt Essen Lebensmittel mexikanisch Streetfood Wrap
Döner|Kebab Falafel Wrap
Falafel|Bällchen Essen Fleischbällchen Kichererbsen Lebensmittel Nahrung
Ei|Frühstück Frühstücksei
Spiegelei in Bratpfanne|braten Kochen Pfanne
Pfannengericht|Essen Paella Reispfanne
Topf mit Essen|Eintopf Gericht Schüssel Suppe
Fondue|Essen geschmolzen Käse Schokolade schweizerisch Topf
Schüssel mit Löffel|brei Cerealien essen Frühstück haferbrei Reisbrei suppe
Salat|Blattgemüse Essen gesund grün
Popcorn|Kino Snack
Butter|Essen Lebensmittel Milchprodukt Nahrung
Salz|gesalzen Geschmack Gewürz salzig Salzstreuer Würze Zutat
Konserve|Büchse Dose essen
Bento-Box|Bento Japanisches essen Sushi
Reiscracker|Cracker
Reisbällchen|Essen japanisch Reis
Reis in Schüssel|Essen
Reis mit Curry|
Schüssel und Essstäbchen|chinesisches Essen dampfend Eiernudeln Nudeln Stäbchen Suppe
Spaghetti|Essse Nudeln mit Tomatensoße Pasta Restaurant
geröstete Süßkartoffel|Essen Gemüse geröstet
Oden|japanisches Gericht Restaurant
Sushi|japanisches Gericht Restaurant
frittierte Garnele|Restaurant tempura
Fischfrikadelle|Fisch Restaurant Spirale
Mondkuchen|Essen Fest Festival Herbst Kuchen Mondfest Pinyin Yuebing
Dango|japanisches Gericht Mochi-Kugeln auf einem Spieß Restaurant
Teigtasche|chinesische dumpling empanada Empanada essen Gyōza Jiaozi kloß Pierogi potsticker
Glückskeks|essen Prophezeiung
Takeaway-Schachtel|chinesisches essen stäbchen Takeaway-Box
Krebs|Krabbe Meer Sternzeichen Strand Tierkreis
Hummer|Lobster Meeresfrucht Meeresfrüchte Meerestier Scheren Tier
Garnele|Gourmet Krustentier Meeresfrucht Shrimp
Tintenfisch|Kalmar Tier
Auster|Meer Muschel Perle tauchen Tier
Softeis|Eis
Wassereis|Eis Sorbet zerstoßen
Eiscreme|Eis Eisbecher Eisdiele
Donut|Doughnut Essen Kuchen süß
Keks|Cookie Plätchen
Geburtstagskuchen|Essen feier Feier Geburtstag Geburtstagstorte happy birthday kerzen Kuchen Lebensmittel Torte
Torte|Kuchen Kuchenstück Stück Tortenstück
Cupcake|Bäckerei Dessert Essen Gebäck Kalorienbombe Konditorei Muffin Nachspeise Streusel süß Zucker
Kuchen|Essen Füllung Gebäck Pastete Torte
Schokoladentafel|Essen Schokolade Süßigkeit
Bonbon|süß Süßigkeit
Lutscher|Lolli Süßigkeit
Pudding|Dessert Flan Nachspeise Nachtisch Schokolade Soße
Honigtopf|Honig süß
Babyflasche|Baby Fläschchen Flasche Kind Milch trinken
Glas Milch|Getränk trinken
Heißgetränk|Cafe dampfend Getränk heiß Kaffee Tasse Tee trinken
Teekanne|Getränk Kanne Lebensmittel Tee brühen Teekrug trinken
Teetasse ohne Henkel|Getränk grüner Tee Oolong Schale
Sake-Flasche mit Tasse|Flasche Getränk Sake und -tasse trinken
Flasche mit knallendem Korken|Champagner Getränk knallen Sekt trinken
Weinglas|Alkohol Bar Glas Wein
Cocktailglas|Bar Cocktail Drink martini
Cocktail|Bar exotisches Getränk
Bierkrug|Bar Bier Krug Oktoberfest prost Weizenbier
Bierkrüge|anstoßen Bier Oktoberfest prosit prost Weizen
Sektgläser|anstoßen Feier feiern Getränk Gläser prost Sekt
Trinkglas|Bar Schnaps Whiskey
Flüssigkeit ausgießen|ausleeren Getränk gießen Glas leer Missgeschick tropfende verschütten
Becher mit Strohhalm|brause erfrischung Saft Selters soda trinken trinkhalm wasser
Bubble Tea|Blase Essen Getränk Lebensmittel Milch Perle Taiwan Tee
Trinkpäckchen|Fruchtsaft Getränk Obstsaft Saft Saftpackung
Mate-Tee|Getränk Tee
Eiswürfel|Eisberg gefroren kalt kühlen Würfel
Essstäbchen|chinesisches essen Hashi japanisches stäbchen Stäbchen
Teller mit Messer und Gabel|Geschirr kochen
Messer und Gabel|Abendessen Besteck Essen Frühstück Geschirr Hunger lecker Mittagessen Restaurant
Löffel|Besteck
Küchenmesser|Messer schneiden
Einmachglas|Einweckglas Essen Gewürzglas leer leerer Behälter leeres Glas Marmeladeglas Schraubglas
Amphore|Gefäß kochen Krug Sternzeichen Tierkreis trinken Vase Wassermann
Globus mit Europa und Afrika|Erde Weltkugel
Globus mit Amerika|Erde Nordamerika Südamerika Weltkugel
Globus mit Asien und Australien|Erde Weltkugel
Globus mit Meridianen|Breitengrad Längengrad
Weltkarte|Karte Landkarte reisen Welt
Umriss von Japan|Karte
Kompass|Himmelsrichtung magnetisch Navigation Orientierung Richtung Windrose
schneebedeckter Berg|Gebirge kalt Schnee
Berg|Gebirge
Vulkan|Ausbruch Berg Lava Vulkanausbruch Wetter
Fuji|Berg Vulkan
Camping|campen Zelt zelten
Strand mit Sonnenschirm|Meer
Wüste|heiß
einsame Insel|einsam Meer Palme Strand verlassen
Nationalpark|Berg Fluss Natur Park Schutzgebiet
Stadion|Arena
antikes Gebäude|antik klassizistisch
Kran|Bau bauen
Ziegelstein|bauen Grenze Klinker Mauer Mauerwerk Mörtel Wand Ziegel Ziegelsteine zugemauert
Felsen|felsig hart Natur schwer Stein steinig
Holz|Baumstamm Feuerholz holzig Holzscheite Lagerfeuer
Hütte|Behausung Gebäude Haus Jurte Objekt Rundhaus Schutz
Wohnhäuser|Dorf Gebäude Haus Häuser Wohnhaus Wohnsiedlung
verfallenes Haus|Gebäude heruntergekommen verfallen verlassen Verlassenes
Haus|Gebäude Zuhause
Haus mit Garten|Baum
Bürogebäude|Hochhaus
japanisches Postgebäude|Japan Post
Postgebäude|Europa Europäisches Post
Krankenhaus|Ambulanz Arzt Gebäude krank Medizin Notaufnahme
Bank|Gebäude Geld
Hotel|Gebäude übernachten Unterkunft
Stundenhotel|Gebäude Hotel Liebe Unterkunft
Minimarkt|einkaufen Gebäude Geschäft Lebensmittel
Schule|Gebäude Schulgebäude
Kaufhaus|einkaufen Gebäude Geschäft shoppen
Fabrik|Fabrikgebäude Gebäude
japanisches Schloss|Bauwerk Gebäude Japan japanisch
Schloss|Bauwerk Burg Europa europäisch Gebäude Märchen Märchenschloss
Hochzeit|Herz Kirche
Tokyo Tower|Fernsehturm Tokio
Freiheitsstatue|Amerika Freiheit
Kirche|Christ Christentum christlich Gebäude Kreuz Religion
Moschee|Islam Moslem Muslim Religion
Hindutempel|Gebäude Hindu Tempel
Synagoge|Jude jüdisch Religion Tempel
Shinto-Schrein|Religion Schrein Shinto
Kaaba|Hajj Islam Moslem Muslim Religion
Springbrunnen|Brunnen Garten Park
Zelt|Camping Campingurlaub Zeltplatz
neblig|Nebel Wetter
Sternenhimmel|City Hochhäuser Nacht Skyline Stadt Sterne
Skyline|Gebäude Großstadt Häuser Hochhäuser Stadt Wolkenkratzer
Sonnenaufgang über Bergen|Berge
Sonnenaufgang über dem Meer|
Abendstimmung in der Stadt|Hochhäuser New York Skyline Sonnenaufgang Sonnenuntergang Wolkenkratzer
Sonnenuntergang in der Stadt|Großstadt Hochhäuser Morgenrot Sonnenaufgang Wolkenkratzer
Brücke vor Nachthimmel|Golden Gate Nacht nachts
heiße Quellen|Dampf dampfend heiß Quelle
Karussellpferd|Karussell Pferd reiten
Spielplatzrutsche|Rutschbahn Rutsche spielen Spielplatz Vergnügungspark
Riesenrad|Freizeitpark Rad Volksfest
Achterbahn|Freizeitpark Volksfest
Barbershop-Säule|Friseur Herrenfriseur Säule
Zirkuszelt|Unterhaltung Zelt Zirkus
Dampflokomotive|Bahn Dampf Dampflok Fahrzeug Lokomotive Schiene Zug
Eisenbahnwagen|Fahrzeug Straßenbahn Straßenbahnwagen Tram Wagen Waggon Wagon Zug
Hochgeschwindigkeitszug mit spitzer Nase|ICE Shinkansen TGV Zug
Hochgeschwindigkeitszug|Bahn Japan Shinkansen Zug
Zug|Bahn Eisenbahn ICE
U-Bahn|Metro
S-Bahn|Bahn ICE Monorail Zug
Bahnhof|Bahn Zug
Straßenbahn|Tram Verkehrsmittel
Einschienenbahn|Bahn Magnetschwebebahn Monorail
Bergbahn|Bahn Bimmelbahn Zug
Straßenbahnwagen|Straßenbahn Tram Tramwagen Transport Verkehrsmittel Waggon
Bus|Fahrzeug Schulbus
Bus von vorne|Verkehrsmittel Vorderansicht
Oberleitungsbus|Straßenbahn Trolleybus
Kleinbus|Bus Fahrzeug
Krankenwagen|Ambulanz Notfall
Feuerwehrauto|Brand Löschfahrzeug
Polizeiwagen|Polizei Streifenwagen
Polizeiwagen von vorne|Polizei Streifenwagen Vorderansicht
Taxi|Auto Fahrzeug
Taxi von vorne|Auto fahren gelb Vorderansicht
Auto|fahren Fahrzeug rot Verkehr
Auto von vorne|Automobil Fahrzeug rot Vorderansicht
Wohnmobil|Auto blau fahren verreisen
Pick-up|Auto fahren Fahrzeug Laster Lastwagen Lieferwagen LKW Transport
Lieferwagen|Lastwagen LKW
Sattelzug|Lastwagen LKW umziehen ziehen um
Traktor|Bauernhof Landwirtschaft Trecker
Rennauto|Autorennen
Motorrad|Moped Motorrennen
Motorroller|Motoroller Roller Vespa
manueller Rollstuhl|Barrierefreiheit Behinderung
elektrischer Rollstuhl|Barrierefreiheit Behinderung
Autorikscha|Fahrzeug Tuk-Tuk
Fahrrad|BMX Rad Radeln Radler Spinning
Tretroller|Roller
Skateboard|Board Brett Räder fahren skaten Skater
Rollschuh|Rollen Rollerskate laufen Schuh Sport
Bushaltestelle|Bus Haltestelle
Autobahn|Schnellstraße
Bahngleis|Bahn Gleise Schienen
Ölfass|Fass Öl
Tanksäule|Benzin Tanke tanken Tankstelle
Autorad|Autoreifen drehen Rad Reifen mit Felgen rotieren
Polizeilicht|Polizei Sirene
horizontale Verkehrsampel|Ampel vertikal
vertikale Verkehrsampel|Ampel horizontal
Stoppschild|achteckig Schild Stopp
Baustellenabsperrung|Baustelle Baustellenschild Schild
Anker|Hafen Meer
Rettungsring|Leben retten Lebensretter Rettung Schwimmring Sicherheit
Segelboot|Boot
Kanu|Boot Wassersport
Schnellboot|Boot Luxus See Sommer Wasser Yacht
Passagierschiff|Aida Rundreise Schiff Seereise Traumschiff
Fähre|Schiff
Motorboot|Boot Schiff
Schiff|Dampfer Kreuzfahrtschiff Traumschiff
Flugzeug|Flieger
kleines Flugzeug|klein Privatjet
Abflug|fliegen Flughafen Flugzeug Start eines Flugzeugs
Landung eines Flugzeugs|Ankunft Flieger Flughafen Flugzeug landen
Fallschirm|Fallschirmspringen Paragliding Skydiving Sport
Sitzplatz|Bus Flugzeug Sitz Zug
Hubschrauber|fliegen Helikopter reisen
Schwebebahn|Hängebahn
Bergschwebebahn|Schwebebahn
Bergseilbahn|Gondel Seilbahn
Satellit|Sputnik Weltraum
Rakete|All Weltraum
fliegende Untertasse|Alien Außerirdisch UFO
Rezeptionsklingel|Klingel
Gepäck|Ballast Hartschalenkoffer Koffer Reise Trolley-Tasche
Sanduhr|Prozess Vorgang läuft Zeit
laufende Sanduhr|Prozess Vorgang läuft
Armbanduhr|Uhr Zeit
Wecker|Uhr Uhrzeit Zeit
Stoppuhr|Uhr Zeit
Zeitschaltuhr|Timer Uhr
Kaminuhr|tick tack Uhr
Ziffernblatt 12:00 Uhr|0 Mittag Mitternacht 12.00 zwölf
12:30 Uhr|00 halb eins Zeit Ziffernblatt 12.30
1:00 Uhr|01 13 Punkt eins Zeit Ziffernblatt 1.00
1:30 Uhr|halb zwei Ziffernblatt 1.30
2:00 Uhr|Zeit Ziffernblatt 2.00
2:30 Uhr|halb drei Zeit Ziffernblatt 2.30
3:00 Uhr|Zeit Ziffernblatt 3.00
3:30 Uhr|halb vier Ziffernblatt 3.30
4:00 Uhr|Zeit Ziffernblatt 4.00
4:30 Uhr|04 16 halb fünf Zeit Ziffernblatt 4.30
5:00 Uhr|05 17 Punkt fünf Zeit Ziffernblatt 5.00
5:30 Uhr|05 17 halb sechs Ziffernblatt 5.30
6:00 Uhr|Zeit Ziffernblatt 6.00
6:30 Uhr|halb sieben Ziffernblatt 6.30
7:00 Uhr|Ziffernblatt 7.00
7:30 Uhr|halb acht Zeit Ziffernblatt 7.30
8:00 Uhr|um Zeit Ziffernblatt 8.00
8:30 Uhr|halb neun Ziffernblatt 8.30
9:00 Uhr|Zeit Ziffernblatt 9.00
9:30 Uhr|halb zehn Zeit Ziffernblatt 9.30
10:00 Uhr|Zeit Ziffernblatt 10.00
10:30 Uhr|halb elf Ziffernblatt 10.30
11:00 Uhr|Zeit Ziffernblatt 11.00
11:30 Uhr|halb zwölf Zeit Ziffernblatt 11.30
Neumond|Mond
erstes Mondviertel|Mond zunehmend
zunehmender Halbmond|Mond zunehmend
zweites Mondviertel|Mond zunehmend
Vollmond|Mond
drittes Mondviertel|abnehmend Mond
abnehmender Halbmond|abnehmend
letztes Mondviertel|abnehmend Mond Nacht
Mondsichel|Mond Nacht
Neumond mit Gesicht|Mond Mondgesicht
Mondsichel mit Gesicht links|Mond Weltall
Mondsichel mit Gesicht rechts|Nacht
Thermometer|Temperatur Wetter
Sonne|Sonnenstrahlen sonnig Strahlen Wetter
Vollmond mit Gesicht|
Sonne mit Gesicht|Sonnengesicht Sonnenschein
Ringplanet|Gasplanet Himmelskörper Planet Saturn
weißer mittelgroßer Stern|astronomie gelber Himmel
funkelnder Stern|funkeln glitzern
Sternschnuppe|Himmel
Milchstraße|Galaxie Universum
Wolke|Wetter wolkig
Sonne hinter Wolke|wolkig
Wolke mit Blitz und Regen|Gewitter Wetter wolkig
Sonne hinter kleiner Wolke|bewölkt kleine Wetter
Sonne hinter großer Wolke|bewölkt große Wetter
Sonne hinter Regenwolke|Wetter
Wolke mit Regen|Regenwolke Wetter
Wolke mit Schnee|kalt Wetter
Wolke mit Blitz|Gewitter Wetter
Wirbelsturm|Tornado Wetter
Nebel|neblig Wetter
Wind|Wetter windig
Wirbel|Spirale Wirbelsturm
Regenbogen|Wetter
geschlossener Regenschirm|Regen
Regenschirm|Bekleidung Regen Wetter
Regenschirm im Regen|
aufgestellter Sonnenschirm|aufgestellt Strand
Hochspannung|Blitz Elektrizität Gefahr Gewitter Hochspannungszeichen Strom
Schneeflocke|Flocke kalt Schnee schneien Wetter Winter
Schneemann im Schnee|
Schneemann ohne Schneeflocken|kalt Schnee Winter
Komet|Weltall
Feuer|brennen Flamme heiß
Tropfen|Schweiß Träne Wasser Wassertropfen
Welle|Meer
Halloweenkürbis|Halloween Herbst Kürbis Kürbislaterne
Weihnachtsbaum|Baum Tanne Weihnachten
Feuerwerk|Silvester
Wunderkerze|Feiern Feuerwerk Party
Feuerwerkskörper|Dynamit Explosion explosiv Feuer Feuerwerk Funken Knall knallen Knaller Kracher Silvester sprengen Sprengstoff Zündstoff
funkelnde Sterne|* funkel funkeln
Luftballon|Ballon Feier Geburtstag
Konfettibombe|Böller Feier juhu Knaller Konfetti Party super yay
Konfettiball|Feier Konfetti Party
Tanabata-Baum|Baum Fest Japan Sternenfest Zettel
Piniendekoration|Japan Neujahrsfest
japanische Puppen|Puppenfest Japan
traditionelle japanische Windsäcke|Feier Karpfen
japanisches Windspiel|Bimmel Feier Glocke Wind
traditionelles Mondfest|Japan Mond
roter Umschlag|Geld Geschenk Glück Hong Bao Hongbao
pinke Schleife|Feier Geschenk pink rosa
Geschenk|Feier Geburtstag Schachtel Schleife Überraschung verpackt Weihnachten
Gedenkschleife|Schleife
Eintrittskarten|Billet Eintrittskarte Ticket
Ticket|Konzert Unterhaltung
Militärorden|Orden
Pokal|Bundesliga Champion gewinnen Preis Sieger Sport Trophäe
Sportmedaille|Gewinn Goldmedaille Medaille
Goldmedaille|Erster Gewinn Medaille 1. Platz
Silbermedaille|Medaille 2. Platz Zweiter
Bronzemedaille|Dritter Medaille 3. Platz
Fußball|Ball Bundesliga Messi
Baseball|Ball
Softball|Ball Baseball Handschuh Sport Unterarm werfen
Basketball|Ball Korb Sport
Volleyball|Ball Sport
Football|American Amerika Ball Sport Super Bowl
Rugbyball|Ball Rugby Sport
Tennisball|Ball Sport Tennis
Frisbee|Disc Disk fliegende Untertasse Scheibe Ultimate
Bowling|Bowlingkugel Kugel Spiel
Kricket|Ball Cricket Schläger
Feldhockey|Hockey Schläger
Eishockey|Eishockey-Schläger und Puck Hockey Schläger
Lacrosse|Ball Schläger Sport Stick Stock Tor
Tischtennis|Ball Ping Pong Schläger Spiel Sport
Badminton|Federball Schläger
Boxhandschuh|Boxen Handschuh Sport
Kampfsportanzug|Judo Kampfkunst Kampfsport Karate Taekwondo
Tor|Fußball Netz Sport
Golffahne|Golfplatz
Schlittschuh|Eislauf
Angel mit Fisch|Angeln Entspannung
Tauchmaske|schnorcheln schwimmen Sport Sporttauchen tauchen
Laufshirt|Laufen mit Schärpe Sport
Ski|und Stöcke
Schlitten|Rodel Rodeln Schnee
Curlingstein|Spiel Sport Stein
Darts|Dart Pfeil Spiel Volltreffer Zielscheibe
Jo-Jo|Spielzeug Yo-Yo
Drachen|fliegen hochfliegen steigen Wind
Wasserpistole|Pistole Revolver Waffe
Billardkugel|8-Ball Billard Kugel schwarz Spiel
Kristallkugel|Wahrsager Zukunft
Zauberstab|Abrakadabra Hexe Hexer Magie magisch Wunder Zauberei Zauberer Zauberin zaubern
Gamepad|Gaming Unterhaltung Videospiel
Joystick|Gaming Videospiel
Spielautomat|Glücksspiel Spiel
Spielwürfel|Casino Spiel Unterhaltung Würfel würfeln Zufall
Puzzleteil|Bestandteile Hinweise Hobby passen puzzeln Puzzle Puzzlestück Puzzleteile Spiel Teile zusammenpassen zusammensetzen
Teddybär|Bär Kuscheltier Plüschteddy Plüschtier Spielwaren Spielzeug Stoffbär Stofftier Teddy
Piñata|Feier Hau drauf mexikanisch Mexiko Objekt Party Pinada Pinata süß Süßigkeiten
Discokugel|Disco Lichtreflexe Party Spiegel Spiegelkugel Tanz tanzen
Matroschka|Babuschka Matrioschka Matrjoschka Puppe Russland Spielzeug
Pik|Karten Kartenspiel
Herz|Kartenspiel
Karo|Kartenspiel
Kreuz|Kartenspiel
Bauer Schach|
Jokerkarte|Joker Spielkarte
Mahjong-Stein|Mahjong roter Drache Spiel
japanische Blumenkarte|Blume Hanafuda Japan Karte
Masken|Kunst Theater Unterhaltung
gerahmtes Bild|Gemälde Kunst malen Rahmen zeichnen Zeichnung
Mischpalette|Farben Kunst Künstler Palette
Faden|Nadel nähen Nähen Nähfaden Nähgarn Rolle Spule Zwirn
Nähnadel|einfädeln Faden Nadel und nähen Nähte schneidern Stiche sticken
Wollknäuel|Ball Garn häkeln Häkeln spinnen stricken Stricken Wolle Zwirn
Knoten|Achterknoten binden Schnur Schnürsenkel Seemansknoten Segelboot segeln Seil verknoten zusammendrehen
Brille|Accessoire
Sonnenbrille|Augen Brille dunkel
Schutzbrille|Augenschutz Brille schweißen Schweißen Schweißerbrille schwimmen Schwimmen tauchen Taucherbrille
Laborkittel|Arzt Arztkittel Doc Doktor Experiment Kleidung Kleidungsstück Labormantel weiße Jacke weißer Mantel Wissenschaftler
Sicherheitsweste|Kleidung Notfall Sicherheit Weste
Hemd mit Krawatte|Kleidung Kragen Schlips
T-Shirt|Kleidung Shirt
Jeans|Hose Kleidung
Schal|Hals kalt Kleidung warm anziehen
Handschuhe|Hand Handschuh
Mantel|brr Jacke kalt Kleidung warm anziehen
Socken|strumpf strümpfe Strümpfe
Kleid|Kleidung
Kimono|japanisch Kleid Kleidung
Sari|Kleid Kleidung
einteiliger Badeanzug|Kleidung
Slip|Badeanzug Einteiler Kleidung Unterwäsche
Shorts|Badebekleidung Badehose Boxershorts Kleidung Schwimmshorts
Bikini|Badeanzug Kleidung
Bluse|Damenmode Kleidung Oberbekleidung Shirt
Faltfächer|Abkühlung Fächer flirten heiß kühlen Luft zufächeln schüchtern spanisch Tanz warm
Geldbörse|Accessoire Brieftasche Münzen Portemonnaie
Handtasche|Accessoire einkaufen Tasche
Clutch|Accessoire Beutel Handtasche Kulturbeutel Tasche Waschtasche
Einkaufstüten|einkaufen Einkaufen shoppen Shopping Tasche Tüte
Schulranzen|Ranzen Rucksack Schule Tornister
Zehensandale|Badelatschen Flipflops Latschen Sandalen Schuh Strandschuh Zehensandalen
Herrenschuh|gehen Herren Schuh
Sportschuh|laufen rennen Schuh Sneaker sportlich Turnschuh
Wanderstiefel|brauner Schuh campen Camping Kleidungsstück Outdoor Rucksacktour Stiefel Wandern Wanderung
flacher Schuh|Ballerina Ballet-Pumps bequem Frauenschuh Kleidungsstück Slipper
Stöckelschuh|Absatz Absatzschuh Damen elegant High Heel Highheels Pumps rot Schuh vornehm
Damensandale|Damen Sandale Schuh
Ballettschuhe|Ballett Kleidung Schuhe Tanz
Damenstiefel|Damen Schuh Stiefel
Haarkamm|afro Afro Pick Haare Kamm kämmen
Krone|König Königin Kopfbedeckung Majestät
Damenhut|mit Schleife Hut Kleidung Kopfbedeckung
Zylinder|Hut Kopfbedeckung Unterhaltung Zauberer Zylinderhut
Doktorhut|Abschlussfeier Diplom
Baseballmütze|Baseball Baseball-Kappe Baseball-mütze Baseballkappe Mütze Schirmkappe
Militärhelm|Armee Heer Helm Kämpfer Kämpferin Krieg Militär Schutzhelm Soldat Soldatin
Rettungshelm|bergen erste Hilfe Helm mit weißem Kreuz retten roter Sanitäter
Gebetskette|beten Gebet Kette Religion Rosenkranz
Lippenstift|Kosmetik Make-up makeup Rot Schminke
Ring|Diamantring Edelstein Schmuck Verlobung
Edelstein|Diamant
durchgestrichener Lautsprecher|leise psst stumm stummgeschaltet
Lautsprecher mit geringer Lautstärke|eingeschaltet Ton an
Lautsprecher mit mittlerer Lautstärke|einer Schallwelle leise mittellaut Ton
Lautsprecher mit hoher Lautstärke|Dezibel laut drei Schallwellen Musik
Lautsprecher|Megafon Schallendes
Megafon|Jubel Lautsprecher
Posthorn|Brief E-Mail Post
Glocke|ding dong Klingeling Ton eingeschaltet
durchgestrichene Glocke|kein ton leise Ton ausgeschaltet
Notenschlüssel|Musik Noten Partitur Violinschlüssel
Musiknote|Lied Melodie Musik Note
Musiknoten|Musik Noten
Studiomikrofon|Mikrofon
Schieberegler|Musik
Drehregler|Bedienknöpfe Knöpfe Stellknöpfe
Mikrofon|Karaoke Singen Unterhaltung
Kopfhörer|Musik Unterhaltung
Radio|Musik
Saxofon|Instrument Musik Musikinstrument
Akkordeon|Akkordeons Concertina Harmonika Instrument Musik Musikinstrument Quetschkommode Quetschkommoden Schifferklavier spielen Ziehharmonika Ziehharmonikas
Gitarre|Instrument Musik Musikinstrument
Klaviatur|Instrument Klavier Musik Musikinstrument Piano Tastatur Tasten
Trompete|Instrument Musik Musikinstrument
Geige|Instrument Musik Musikinstrument Violine
Banjo|Instrument Musik Saiteninstrument Zupfinstrument
Trommel|Drumsticks Instrument Musik Schlägel Sticks Trommelstöcke
afrikanische Trommel|Conga Handtrommel Instrument Musikinstrument Rhythmus trommeln
Maracas|Cha-Cha-Cha Instrument Musik Musikinstrument musizieren Party Percussion Rassel rasseln Tanz tanzen
Flöte|Band Blaskapelle Holzblasinstrument Instrument Musik Musikinstrument musizieren Orchester Spielmannszug
Mobiltelefon|Handy iPhone Smartphone telefonieren
Mobiltelefon mit Pfeil|Anruf Anrufen Handy iPhone Kommunikation WhatsApp
Telefon|Anruf anrufen Festnetz
Telefonhörer|anrufen Hörer Kommunikation Telefon
Pager|Kommunikation Piepser
Faxgerät|Fax Kommunikation
Batterie|Akku
schwache Batterie|Akku fast leer aufladen Elektronik Ladestand niedriger Akkustand schwacher
Netzstecker|Stecker Stromstecker
Laptop|Bildschirm Computer Computermonitor Monitor Notebook PC
Desktopcomputer|Bildschirm Computer Desktop iMac Monitor
Drucker|Computer
Tastatur|Computer Keyboard
Computermaus|Computer Maus
Trackball|Computer
Minidisc|MD Minidisk
Diskette|Datenträger
CD|Blu-Ray DVD
DVD|blu-ray CD computer
Abakus|Abaki Abakusse Berechnung Kalkulation Mathe Mathematik Rechenhilfe Rechenrahmen Rechenschieber Rechnen zählen Zählrahmen
Filmkamera|Film Kino Unterhaltung
Filmstreifen|Film Filmband Kino
Filmprojektor|Kino Unterhaltung
Filmklappe|Film Klappe Unterhaltung
Fernseher|Fernsehen Film TV
Fotoapparat|Fotos Kamera
Fotoapparat mit Blitz|
Videokamera|filmen Videos
Videokassette|vhs Video
Lupe nach links|Suche Vergrößerungsglas
Lupe nach rechts|Suche Vergrößerungsglas
Kerze|Licht
Glühbirne|hell Idee Lampe Licht
Taschenlampe|Lampe Licht
rote Papierlaterne|Izakaya Japanische Laterne japanisches Lokal
Öllampe|Diya Lampe Öl
Notizbuch mit dekorativem Einband|
geschlossenes Buch|geschlossen
offenes Buch|Bibliothek blättern geöffnet lernen lesen offen Seite
grünes Buch|grün lesen
blaues Buch|blau
orangefarbenes Buch|orangefarben
Bücherstapel|Bücher Fantasie lesen Roman
Notizbuch|Notizen
Spiralblock|Notizblock
teilweise eingerolltes Blatt|Dokument Papier Seite
Schriftrolle|Papier
Vorderseite eines Blattes|Dokument Papier Seite
Zeitung|Medien Nachrichten Presse
zusammengerollte Zeitung|zusammengerollt
Pagemarker|Notizen
Lesezeichen|Etikett Lesen
Etikett|Label Marke
Geldsack|Geld Moneten reich Sack
Münze|bezahlen Dollar Euro Geld Gold Goldesel Metall reich Schatz Silber sparen
Yen-Banknote|Geld Geldschein Yen
Dollar-Banknote|Dollar Geld Geldschein Währung
Euro-Banknote|Euro Euroschein Geld Geldschein
Pfund-Banknote|Geld Geldschein Pfund
Geldschein mit Flügeln|Bank Euro Geld Knete Moneten
Kreditkarte|Bankkarte EC-Karte Geldkarte Guthaben Karte
Beleg|Abrechnung Aufstellung Blatt Buchhalter Buchhaltung Quittung Rechnung Rechnungswesen Schriftstück
steigende Kurve mit Yen-Zeichen|Diagramm Markt Steigender Trend
Briefumschlag|Brief E-Mail
E-Mail|Brief E-Mail-Symbol Post
eingehender Briefumschlag|E-Mail empfangen Umschlag
Umschlag mit Pfeil|E-Mail gesendet
Postausgang|Ablage E-Mail
Posteingang|Ablage E-Mail
Paket|Päckchen
geschlossener Briefkasten mit Post|E-Mail geschlossen
geschlossener Briefkasten ohne Post|geschlossen keine E-Mail
offener Briefkasten mit Post|E-Mail offen
offener Briefkasten ohne Post|keine E-Mail offen
Briefkasten|Brief Post
Urne mit Wahlzettel|Wahlen
Bleistift|Stift
schwarzer Federhalter|Füller schwarz Stift
Füllhalter|Füller Füllfedehalter Füllfederhalter schreiben Stift
Kugelschreiber|Stift
Pinsel|Kunst malen
Wachsmalstift|Buntstift Filzstift
Papier und Bleistift|Kurzmitteilung Nachricht Notiz Schreibblock schreiben
Aktentasche|Tasche
Ordner|Akten Büro Dokument geschlossen
geöffneter Ordner|Dokument offen
Karteireiter|Akten Büro Büroausstattung Büromaterial Karteibahnen Karteikarten
Kalender|Datum Kalenderblatt
Abreißkalender|Datum Kalender Termin
Notizblock|Block Notiz Papier
Spiralkalender|Kalender
Rotationskartei|Visitenkarten
Aufwärtstrend|Diagramm Kurve steigend
Abwärtstrend|Diagramm fallend Kurve
Balkendiagramm|Balken Diagramm
Klemmbrett|Clipboard Clpboard Zwischenablage
Reißzwecke|anpinnen
Stecknadel|anpinnen Reißzwecke rund runde
Büroklammer|
verhakte Büroklammern|Büroklammer verhakt
Lineal|
dreieckiges Lineal|Geodreieck
Schere|schneiden schnipp
Karteikasten|Büroausstattung Büromaterial
Aktenschrank|Ablage Archiv Schublade
Papierkorb|Abfalleimer
geschlossenes Schloss|Datenschutz geschlossen Sicherheit
offenes Schloss|nicht gesichert offen
Schloss mit Füller|Datenschutz privat Sicherheit
Schloss mit Schlüssel|Datenschutz privat Sicherheit
Schlüssel|Passwort schließen
alter Schlüssel|alt Schloss
Hammer|Werkzeug
Axt|Beil hacken Holz spalten Werkzeug
Pickel|Werkzeug
Hammer und Pickel|Arbeiter Werkzeug
Hammer und Schraubenschlüssel|Werkzeug
Dolch|Schwert Waffe
gekreuzte Schwerter|gekreuzt Waffe
Bombe|Comic Dynamit Explodieren
Bumerang|Aborigines Australien Boomerang Schleuder Waffe werfen
Pfeil und Bogen|
Schutzschild|Schild
Handsäge|Holz Säge sägen Tischler trimmen Werkzeug
Schraubenschlüssel|Werkzeug
Schraubenzieher|Schraube schrauben Schraubendreher Werkzeug
Mutter und Schraube|
Zahnrad|Werkzeug
Schraubzwinge|Werkzeug
Waage|Gerechtigkeit Gewicht Werkzeug wiegen
Blindenstock|Barrierefreiheit Behinderung blind Gehstock
Linksymbol|Kettenglieder verknüpfen Verknüpfung Verknüpfungssymbol zwei Ringe
gebrochene Kette|brechen Freiheit gebrochen Handschellen zerbrechen
Ketten|Eisen Kette
Haken|Angelhaken aufhaken aufhängen einhaken hängen Metallhaken
Werkzeugkasten|Box Handkasten Kasten Kiste Mechaniker rote Werkzeug Werkzeugkiste Werkzeugkoffer
Magnet|Anziehung Anziehungskraft Hufeisen magnetisch Pole positiv negativ U-Form
Leiter|hochsteigen Holzleiter klettern Sprosse Stufe
Destillierapparat|Werkzeug
Reagenzglas|Chemie Chemikalie Chemiker Experiment Labor Substanz Versuche Wissenschaft
Petrischale|Bakterien Bakterienkultur Biologe Biologie Biologin Kultur Labor Pipette Probe
DNA|Biologe Biologie Biologin DNS Evolution Gen Genetik Genmanipulation Leben
Mikroskop|Labor untersuchen Wissenschaft
Teleskop|Himmel
Satellitenschüssel|Antenne Sat-Schüssel Satschüssel Schüssel
Spritze|Arzt impfen Impfung Injektion Kanüle Nadel
Blutstropfen|Blutspende Flüssigkeit Medizin Menstruation
Kapsel|Arznei Arzt Medizin Pille Tabletten
Heftpflaster|Pflaster verletzt Wunde
Krücke|Behinderung Beinverletzung Fußverletzung Gehhilfe Gehstütze Hilfe Schmerzen Stock verletzt Verletzung
Stethoskop|abhören Arzt Doktor Herz Herzschlag Medizin Untersuchung
Röntgenbild|durchleuchten Knochen Medizin Radiologie Rippen Röntgen Röntgenstrahlen Skelett
Tür|Eingang geschlossen
Fahrstuhl|Aufzug Haus Lift Symbol Transport
Spiegel|Holzspiegel Reflexion Spiegelbild Wandspiegel
Fenster|Aussicht durchsichtig Fensterrahmen frische Luft Glas Haus lüften Öffnung Rahmen
Bett|Hotel schlafen Übernachtung
Sofa und Lampe|Couch
Stuhl|Holzstuhl Möbel sitzen
Toilette|Klo WC
Saugglocke|Abfluss Gummiglocke Klempner Klo Pömpel Pümpel Sanitär Saugglocken Toilette verstopft WC Werkzeug
Dusche|Duschkopf
Badewanne|Bad Badezimmer Dusche
Mausefalle|anlocken Falle Käse Maus Mäusefalle
Rasierer|Klinge rasieren Rasiermesser scharf
Creme|Feuchtigkeitscreme Feuchtigkeitsmilch Haarwaschmittel Körpercreme Lotion Nachtcreme Shampoo Sonnencreme
Sicherheitsnadel|Punk Windel
Besen|fegen Fegen Hexe Hexenbesen kehren Kehren reinigen sauber machen säubern
Korb|Bauernhof Landwirtschaft Picknick Tragekorb Wäsche Wäschekorb
Küchenrolle|Hygiene Klopapier Papierrolle Papiertücher Toilette Toilettenpapier WC WC-Papier
Eimer|Behälter Bottich Kübel Wassereimer
Seife|baden Baden putzen reinigen Riegel sauber machen säubern Schaum schäumen Seifenschale Seifenstück
Blasen|Perlen reinigen Schaum schweben Seife Seifenblasen unter Wasser Wasserblasen
Zahnbürste|Badezimmer Bürste Körperpflege Mundhygiene putzen sauber Zähne Zahnhygiene
Schwamm|absorbieren aufsaugen löchrig porös putzen Putzmittel reinigen sauber machen Schaum schäumen
Feuerlöscher|Feuer löschen
Einkaufswagen|einkaufen
Zigarette|Kippe Rauchen Rauchersymbol
Sarg|Beerdigung Tod tot Vampir
Grabstein|Friedhof Grab RIP tot
Urne|Beerdigung Tod tot
Nazar-Amulett|Amulett blau böser Blick Glasperle Glücksbringer Kügelchen Nazar Perle Talisman
Hamsa|Amulett Auge in offener Hand Fatima Glückssymbol jüdisch Maria muslimisch Schutz
Statue|Gesicht Maske Osterinsel
Protestschild|Ankündigung Bekanntmachung Demonstration Hinweis Mahnwache Plakat Protest Schild
Ausweis|Dokument Führerschein Karte Pass Personalausweis Plakette Reisepass
Symbol „Geldautomat“|ATM Geldautomat
Symbol „Papierkorb“|Abfall Müll Mülleimer Sauberkeit wegschmeißen wegwerfen
Trinkwasser|Wasser Wasserhahn
Symbol „Rollstuhl“|barrierefrei behindertengerecht Rollstuhl
Herren|Herrentoilette WC
Damen|Damentoilette WC
Toiletten|Toilette WC
Symbol „Baby“|Baby Wickelraum
WC|Toilette
Passkontrolle|Pass
Zollkontrolle|Zoll
Gepäckausgabe|Gepäck
Gepäckaufbewahrung|Gepäck Schließfach
Warnung|Achtung Dreieck Vorsicht Warnschild
Kinder überqueren die Straße|Kinder-queren-die-Straße-Schild Straßenschild Vorsicht
Zutritt verboten|Einbahnstrasse kein keine Durchfahrt Zutritt-verboten-Schild
Verboten|kein zutritt Kein-Zutritt-Zeichen Verbotszeichen
Fahrräder verboten|Fahhrad Fahrrad-verboten-Schild Radfahren
Rauchverbot|Rauchen verboten Zigarette
Abfall verboten|Müll Müll-verboten-Zeichen
Kein Trinkwasser|verboten verschmutzt Wasser
Fußgänger verboten|Fußgänger-verboten-Schild
Mobiltelefone verboten|Handy Mobiltelefon Verbot
Minderjährige verboten|Erwachsene Mindestalter nicht jugendfrei Zeichen mit durchgestrichener 18
Radioaktiv|
Biogefährdung|Zeichen
Pfeil nach oben|aufwärts Aufwärtspfeil Norden
Pfeil nach rechts oben|Nordosten
Pfeil nach rechts|Osten Rechtspfeil
Pfeil nach rechts unten|Südosten
Pfeil nach unten|abwärts Abwärtspfeil Süden
Pfeil nach links unten|
Pfeil nach links|Linkspfeil Westen
Pfeil nach links oben|Nordwesten
Pfeil nach oben und unten|entgegengesetzt
Pfeil nach links und rechts|entgegengesetzt
geschwungener Pfeil nach links|geschwungen
geschwungener Pfeil nach rechts|geschwungen umdrehen
geschwungener Pfeil nach oben|geschwungen
geschwungener Pfeil nach unten|geschwungen
kreisförmige Pfeile im Uhrzeigersinn|
Pfeile gegen den Uhrzeigersinn|kreisförmige Kreisförmige
BACK-Pfeil|links Pfeil zurück
END-Pfeil|Ende-Zeichen links Pfeil
ON!-Pfeil|anschalten Ein-Zeichen einschaltem Pfeil rechts und links
SOON-Pfeil|Bald-Zeichen Pfeil rechts
TOP-Pfeil|Pfeil nach oben Top-Zeichen
religiöse Stätte|Kultstätte Religion
Atomzeichen|Atheist Atom
om|Hinduismus Religion
Davidstern|jüdisch Religion
Dharma-Rad|Buddhismus Dharma
Yin und Yang|Daoismus Religion
lateinisches Kreuz|Christentum lateinisch Religion römisch
orthodoxes Kreuz|Christentum orthodox Religion
Hilal und Stern|Islam Muslim Religion
Friedenszeichen|Friedensbewegung Friedenssymbol
Menora|Leuchter Religion
Hexagramm mit Punkt|Wahrsager
Khanda|Deg Tegh Fateh Glaube Khalsa Khanda-Emblem Religion Schwert Sikh Sikhismus
Widder (Sternzeichen)|Sternzeichen
Stier (Sternzeichen)|Horoskop Sternzeichen
Zwillinge (Sternzeichen)|Horoskop Sternzeichen Zwilling
Krebs (Sternzeichen)|Sternzeichen
Löwe (Sternzeichen)|Horoskop Sternzeichen
Jungfrau (Sternzeichen)|Horoskop Sternzeichen
Waage (Sternzeichen)|Horoskop Sternzeichen
Skorpion (Sternzeichen)|Horoskop Sternzeichen
Schütze (Sternzeichen)|Sternzeichen
Steinbock (Sternzeichen)|Sternzeichen
Wassermann (Sternzeichen)|Sternzeichen
Fische (Sternzeichen)|Horoskop Sternzeichen
Schlangenträger|Schlagenträger Sternbild
Zufallsmodus|gekreuzt Pfeile Richtung verschlungene nach rechts Verschlungene
Wiederholen|im Uhrzeigersinn keycap Pfeile tastenkappe
Titel wiederholen|dasselbe einmal im Uhrzeigersinn noch Pfeile
Wiedergabe|abspielen Dreieck Pfeil rechts
Doppelpfeile nach rechts|Doppelpfeil überspringen vorwärts weiter
Nächster Titel|Doppelpfeil Dreieck vorwärts weiter
Wiedergabe oder Pause|Dreieck Pfeil rechts
Pfeil zurück|Dreieck links
Zurückspulen|Doppelpfeil Doppelpfeile nach links Dreieck Pfeil vorheriger Titel zurück
Vorheriger Titel|Doppelpfeil Dreieck Pfeil zurück
Aufwärts-Schaltfläche|aufwärts nach oben Pfeil Schaltfläche
Doppelpfeile nach oben|aufwärts Doppelpfeil doppelt Pfeil
Abwärts-Schaltfläche|abwärts nach unten Pfeil Schaltfläche
Doppelpfeile nach unten|Doppelpfeil doppelt abwärts Pfeil
Pause|keycap Streifen Tastenkappe vertikal
Stopp|Aufnahme stoppen keycap Quadrat Tastenkappe
Aufnehmen|Aufnahme keycap Kreis Tastenkappe
Auswerfen|Auswurf Auswurftaste Medien
Kinosymbol|Film Filmkamera in blauem Quadrat Kino Unterhaltung
Taste Dimmen|gedimmt Helligkeit schwache Schwache
Heller-Taste|heller Helligkeit starke Starke
balkenförmige Signalstärkenanzeige|Empfang Mobilfunksignal Mobiltelefon Signalstärke
WLAN|Computer drahtlos Hotspot Internet kabellos Netzwerk Router Verbindung Wi-Fi
Vibrationsmodus|Handy Kommunikation Mobiltelefon Symbol für Vibrationsalarm Vibration vibrieren
Mobiltelefon aus|ausschalten Handy
Frauensymbol|Frau weiblich Zeichen
Männersymbol|Mann Symbol Zeichen
Transgender-Symbol|Symbol für Transgender
mal|× abbrechen Multiplikation Multiplikationszeichen multiplizieren x
plus|+ addieren mathe Pluszeichen
minus|- − Mathe Minuszeichen
geteilt durch|÷ Division Divisionszeichen Geteiltzeichen Mathe
Gleichheitszeichen extrafett|gleich Gleichheit ist Mathematik Vergleichszeichen
Unendlichkeit|ewig grenzenlos unendlich
doppeltes Ausrufezeichen|doppelt muss rot Satzzeichen
Ausrufe- und Fragezeichen|Ausrufezeichen rot Satzzeichen
rotes Fragezeichen|Frage rot Satzzeichen warum wieso
weißes Fragezeichen|Frage Satzzeichen warum weiß
weißes Ausrufezeichen|muss Satzzeichen weiß
rotes Ausrufezeichen|! rot Satzzeichen
Wellenlinie|gewellt Linie
Geldwechsel|Geld Währung Wechsel
Dollarzeichen extrafett|bezahlen Dollar Dollar-Zeichen Geld Knete Moneten teuer USD Währung
Äskulapstab|Apotheke Arznei Asklepiosstab Medizin
Recycling-Symbol|grüne Punkt grüner Recycling
Lilie|Fleur-de-Lis
Dreizack|Anker Poseidon Triton
Namensschild|Schild
japanisches Anfänger-Zeichen|Anfänger Symbol
hohler roter Kreis|großer Großer o rot
weißes Häkchen|abgehakt erledigt
abgehaktes Kästchen|✓ Abstimmungsfeld mit Häkchen ankreuz Feld Wahlurne
kräftiges Häkchen|abhaken erledigt fertig Haken
Kreuzzeichen|abbrechen durchgestrichen mal Multiplikation multiplizieren Rotes Kreuz x
angekreuztes Kästchen|Feld Kreuz Kreuzsymbol im Quadrat X
Schleife|
Doppelschleife|blau Rechteck Schleife
Teilalternationszeichen|japanisch Zeichensetzung
achtzackiger Stern|* achtzackig grün Quadrat
achtstrahliger Stern|*
Funkeln|* grün Quadrat
Copyright|C
Registered-Trademark|Markenzeichen R
Markenzeichen|TM Trademark
Taste: #|
Taste: *|
Taste: 0|null
Taste: 1|eins
Taste: 2|zwei
Taste: 3|drei
Taste: 4|vier
Taste: 5|fünf
Taste: 6|sechs
Taste: 7|sieben
Taste: 8|acht
Taste: 9|neun
Taste: 10|
Eingabesymbol lateinische Großbuchstaben|abcd Buchstaben Eingabe großschreiben lateinisch
Eingabesymbol lateinische Kleinbuchstaben|
Eingabesymbol Zahlen|1234 Eingabe Symbol Ziffern
Eingabesymbol Sonderzeichen|& % ♪ 〒 Eingabe keycap Symbol Tastenkappe
Eingabesymbol lateinische Buchstaben|abc Alphabet Eingabe lateinisch Symbol
Großbuchstabe A in rotem Quadrat|Blut Blutgruppe negativ positiv
Großbuchstaben AB in rotem Quadrat|Blut Blutgruppe negativ positiv
Großbuchstabe B in rotem Quadrat|Blut Blutgruppe negativ positiv
Großbuchstaben CL in rotem Quadrat|
Wort „Cool“ in blauem Quadrat|Cool
Wort „Free“ in blauem Quadrat|Free
Buchstabe „i“ in blauem Quadrat|i Information
Großbuchstaben ID in lila Quadrat|
Buchstabe „M“ in Kreis|eingekreist Großbuchstabe M
Wort „New“ in blauem Quadrat|Neu New
Großbuchstaben NG in blauem Quadrat|
Großbuchstabe O in rotem Quadrat|0 Blut Blutgruppe negativ positiv
Großbuchstaben OK in blauem Quadrat|keycap okay Taste Tastenkappe
Großbuchstabe P in blauem Quadrat|parken Parkplatz Taste
SOS-Zeichen|Hilfe SOS
Schriftzug „UP!“ im blauen Quadrat|Keycap Taste Tastenkappe UP UP!
Schriftzug VS in orangem Quadrat|gegen Taste versus
Schriftzeichen „koko“|japanisches
Schriftzeichen „sa“|japanisches
Schriftzeichen für „Monatsbetrag“|japanisch monatlich Monatsbetrag Mond Taste
Schriftzeichen für „nicht gratis“|berechnen existieren japanisch nicht gratis Taste
Schriftzeichen für „reserviert“|Finger japanisches reserviert „Finger“
Schriftzeichen für „Schnäppchen“|japanisches Schnäppchen „Vorteil“ Vorteil
Schriftzeichen für „Rabatt“|japanisches Rabatt „teilen“ teilen
Schriftzeichen für „gratis“|gratis japanisches „Verhandlung“ Verhandlung
Schriftzeichen für „verbieten“|japanisches Kanji verbieten
Schriftzeichen für „akzeptieren“|akzeptieren japanisch
Schriftzeichen für „anwenden“|anwenden chinesisches japanisches
Schriftzeichen für „Note zum Bestehen“|bestanden bestehen chinesisches japanisches „zusammen“ zusammen
Schriftzeichen für „Zimmer frei“|chinesisches japanisches leer „leer“ Zimmer frei
Schriftzeichen für „Gratulation“|chinesisches Gratulation japanisches
Schriftzeichen für „Geheimnis“|chinesisches Geheimnis japanisches Japanisches
Schriftzeichen für „Geöffnet“|Betrieb chinesisches geöffnet japanisches „Betrieb“
Schriftzeichen für „Kein Zimmer frei“|belegt besetzt chinesisches Fülle japanisches Kanji kein frei „Fülle“
roter Punkt|Ball rot
oranger Punkt|Form Kreis orange Scheibe
gelber Punkt|Form gelb gelbe Scheibe Kreis
grüner Punkt|Form grün grüne Scheibe Kreis
blauer Punkt|Ball blau Großer Kreis
lila Punkt|Form Kreis Scheibe violett
brauner Punkt|braun braune Scheibe Kreis Form
schwarzer Punkt|Ball Großer Kreis rund schwarz
weißer Punkt|Ball Großer Kreis weiß
rotes Quadrat|Form rot Viereck
oranges Quadrat|Form orange Viereck
gelbes Quadrat|Form gelb Viereck
grünes Quadrat|Form grün Viereck
blaues Quadrat|blau Viereck Form
lila Quadrat|Form Viereck violett
braunes Quadrat|braun Viereck Form
großes schwarzes Quadrat|schwarz
großes weißes Quadrat|weiß
mittelgroßes schwarzes Quadrat|schwarz
mittelgroßes weißes Quadrat|weiß
mittelkleines schwarzes Quadrat|schwarz
mittelkleines weißes Quadrat|geometrisch weiß
kleines schwarzes Quadrat|Punkt schwarz
kleines weißes Quadrat|weiß
große orangefarbene Raute|orangefarben
große blaue Raute|blau
kleine orangefarbene Raute|orangefarben
kleine blaue Raute|blau
rotes Dreieck mit der Spitze nach oben|aufwärts rot
rotes Dreieck mit der Spitze nach unten|abwärts rot
Rautenform mit Punkt|Diamant
Optionsfeld|Schaltfläche
weiße quadratische Schaltfläche|Quadrat quadratisch weiß
schwarze quadratische Schaltfläche|quadratisch schwarz
Zielflagge|Flagge formel 1 karierte nascar Rennen Sport
Wimpel|Dreiecksflagge Flagge rot Standortflagge
überkreuzte Flaggen|Japan japanische
schwarze Flagge|Fahne wehen Wehende
weiße Flagge|Fahne wehen Wehende
Regenbogenflagge|bisexuell bunt Fahne Flagge lesbisch lgbt lgbtq Pride queer Regenbogen schwul trans
Transgender-Flagge|Flagge Transgender
Piratenflagge|Jolly Roger Pirat Piratenfahne Schatz
Flagge: Ascension|
Flagge: Andorra|
Flagge: Vereinigte Arabische Emirate|
Flagge: Afghanistan|
Flagge: Antigua und Barbuda|
Flagge: Anguilla|
Flagge: Albanien|
Flagge: Armenien|
Flagge: Angola|
Flagge: Antarktis|
Flagge: Argentinien|
Flagge: Amerikanisch-Samoa|
Flagge: Österreich|
Flagge: Australien|
Flagge: Aruba|
Flagge: Ålandinseln|
Flagge: Aserbaidschan|
Flagge: Bosnien und Herzegowina|
Flagge: Barbados|
Flagge: Bangladesch|
Flagge: Belgien|
Flagge: Burkina Faso|
Flagge: Bulgarien|
Flagge: Bahrain|
Flagge: Burundi|
Flagge: Benin|
Flagge: St. Barthélemy|
Flagge: Bermuda|
Flagge: Brunei Darussalam|
Flagge: Bolivien|
Flagge: Karibische Niederlande|
Flagge: Brasilien|
Flagge: Bahamas|
Flagge: Bhutan|
Flagge: Bouvetinsel|
Flagge: Botsuana|
Flagge: Belarus|
Flagge: Belize|
Flagge: Kanada|
Flagge: Kokosinseln|
Flagge: Kongo-Kinshasa|
Flagge: Zentralafrikanische Republik|
Flagge: Kongo-Brazzaville|
Flagge: Schweiz|
Flagge: Côte d’Ivoire|
Flagge: Cookinseln|
Flagge: Chile|
Flagge: Kamerun|
Flagge: China|
Flagge: Kolumbien|
Flagge: Clipperton-Insel|
Flagge: Costa Rica|
Flagge: Kuba|
Flagge: Cabo Verde|
Flagge: Curaçao|
Flagge: Weihnachtsinsel|
Flagge: Zypern|
Flagge: Tschechien|
Flagge: Deutschland|
Flagge: Diego Garcia|
Flagge: Dschibuti|
Flagge: Dänemark|
Flagge: Dominica|
Flagge: Dominikanische Republik|
Flagge: Algerien|
Flagge: Ceuta und Melilla|
Flagge: Ecuador|
Flagge: Estland|
Flagge: Ägypten|
Flagge: Westsahara|
Flagge: Eritrea|
Flagge: Spanien|
Flagge: Äthiopien|
Flagge: Europäische Union|
Flagge: Finnland|
Flagge: Fidschi|
Flagge: Falklandinseln|
Flagge: Mikronesien|
Flagge: Färöer|
Flagge: Frankreich|
Flagge: Gabun|
Flagge: Vereinigtes Königreich|
Flagge: Grenada|
Flagge: Georgien|
Flagge: Französisch-Guayana|
Flagge: Guernsey|
Flagge: Ghana|
Flagge: Gibraltar|
Flagge: Grönland|
Flagge: Gambia|
Flagge: Guinea|
Flagge: Guadeloupe|
Flagge: Äquatorialguinea|
Flagge: Griechenland|
Flagge: Südgeorgien und die Südlichen Sandwichinseln|
Flagge: Guatemala|
Flagge: Guam|
Flagge: Guinea-Bissau|
Flagge: Guyana|
Flagge: Sonderverwaltungsregion Hongkong|
Flagge: Heard und McDonaldinseln|
Flagge: Honduras|
Flagge: Kroatien|
Flagge: Haiti|
Flagge: Ungarn|
Flagge: Kanarische Inseln|
Flagge: Indonesien|
Flagge: Irland|
Flagge: Israel|
Flagge: Isle of Man|
Flagge: Indien|
Flagge: Britisches Territorium im Indischen Ozean|
Flagge: Irak|
Flagge: Iran|
Flagge: Island|
Flagge: Italien|
Flagge: Jersey|
Flagge: Jamaika|
Flagge: Jordanien|
Flagge: Japan|
Flagge: Kenia|
Flagge: Kirgisistan|
Flagge: Kambodscha|
Flagge: Kiribati|
Flagge: Komoren|
Flagge: St. Kitts und Nevis|
Flagge: Nordkorea|
Flagge: Südkorea|
Flagge: Kuwait|
Flagge: Kaimaninseln|
Flagge: Kasachstan|
Flagge: Laos|
Flagge: Libanon|
Flagge: St. Lucia|
Flagge: Liechtenstein|
Flagge: Sri Lanka|
Flagge: Liberia|
Flagge: Lesotho|
Flagge: Litauen|
Flagge: Luxemburg|
Flagge: Lettland|
Flagge: Libyen|
Flagge: Marokko|
Flagge: Monaco|
Flagge: Republik Moldau|
Flagge: Montenegro|
Flagge: St. Martin|
Flagge: Madagaskar|
Flagge: Marshallinseln|
Flagge: Nordmazedonien|
Flagge: Mali|
Flagge: Myanmar|
Flagge: Mongolei|
Flagge: Sonderverwaltungsregion Macau|
Flagge: Nördliche Marianen|
Flagge: Martinique|
Flagge: Mauretanien|
Flagge: Montserrat|
Flagge: Malta|
Flagge: Mauritius|
Flagge: Malediven|
Flagge: Malawi|
Flagge: Mexiko|
Flagge: Malaysia|
Flagge: Mosambik|
Flagge: Namibia|
Flagge: Neukaledonien|
Flagge: Niger|
Flagge: Norfolkinsel|
Flagge: Nigeria|
Flagge: Nicaragua|
Flagge: Niederlande|
Flagge: Norwegen|
Flagge: Nepal|
Flagge: Nauru|
Flagge: Niue|
Flagge: Neuseeland|
Flagge: Oman|
Flagge: Panama|
Flagge: Peru|
Flagge: Französisch-Polynesien|
Flagge: Papua-Neuguinea|
Flagge: Philippinen|
Flagge: Pakistan|
Flagge: Polen|
Flagge: St. Pierre und Miquelon|
Flagge: Pitcairninseln|
Flagge: Puerto Rico|
Flagge: Palästinensische Autonomiegebiete|
Flagge: Portugal|
Flagge: Palau|
Flagge: Paraguay|
Flagge: Katar|
Flagge: Réunion|
Flagge: Rumänien|
Flagge: Serbien|
Flagge: Russland|
Flagge: Ruanda|
Flagge: Saudi-Arabien|
Flagge: Salomonen|
Flagge: Seychellen|
Flagge: Sudan|
Flagge: Schweden|
Flagge: Singapur|
Flagge: St. Helena|
Flagge: Slowenien|
Flagge: Spitzbergen und Jan Mayen|
Flagge: Slowakei|
Flagge: Sierra Leone|
Flagge: San Marino|
Flagge: Senegal|
Flagge: Somalia|
Flagge: Suriname|
Flagge: Südsudan|
Flagge: São Tomé und Príncipe|
Flagge: El Salvador|
Flagge: Sint Maarten|
Flagge: Syrien|
Flagge: Eswatini|
Flagge: Tristan da Cunha|
Flagge: Turks- und Caicosinseln|
Flagge: Tschad|
Flagge: Französische Süd- und Antarktisgebiete|
Flagge: Togo|
Flagge: Thailand|
Flagge: Tadschikistan|
Flagge: Tokelau|
Flagge: Timor-Leste|
Flagge: Turkmenistan|
Flagge: Tunesien|
Flagge: Tonga|
Flagge: Türkei|
Flagge: Trinidad und Tobago|
Flagge: Tuvalu|
Flagge: Taiwan|
Flagge: Tansania|
Flagge: Ukraine|
Flagge: Uganda|
Flagge: Amerikanische Überseeinseln|
Flagge: Vereinte Nationen|
Flagge: Vereinigte Staaten|
Flagge: Uruguay|
Flagge: Usbekistan|
Flagge: Vatikanstadt|
Flagge: St. Vincent und die Grenadinen|
Flagge: Venezuela|
Flagge: Britische Jungferninseln|
Flagge: Amerikanische Jungferninseln|
Flagge: Vietnam|
Flagge: Vanuatu|
Flagge: Wallis und Futuna|
Flagge: Samoa|
Flagge: Kosovo|
Flagge: Jemen|
Flagge: Mayotte|
Flagge: Südafrika|
Flagge: Sambia|
Flagge: Simbabwe|
Flagge: England|
Flagge: Schottland|
Flagge: Wales|''',
};
