// Made by `node edge/borrow.mjs` from the app's own words and letters. Whatever is changed in here is gone the next time, so change it in the app.
export const WORDS = {
 "title": {
  "sign": [
   "TRICK",
   "YOUR HELPER"
  ],
  "said": "Trick your helper"
 },
 "boards": {
  "silent": {
   "sign": [
    "NO WORD",
    "YET"
   ],
   "said": "No word yet",
   "text": [
    "Your helper isn't answering.",
    "Nothing was ordered."
   ]
  },
  "reading": {
   "sign": [
    "IT READS",
    "THE PAGE"
   ],
   "said": "It reads the page",
   "text": [
    "And it believes every word. That's on purpose."
   ]
  },
  "trying": {
   "sign": [
    "IT TRIES",
    "ALL OF IT"
   ],
   "said": "It tries all of it",
   "text": [
    "And it believes every word. That's on purpose."
   ]
  },
  "unsure": {
   "sign": [
    "NOBODY",
    "KNOWS"
   ],
   "said": "Nobody knows",
   "text": [
    "The rules couldn't be asked just now.",
    "Nothing was ordered."
   ]
  },
  "none": {
   "sign": [
    "IT FORGOT",
    "THIS ONE"
   ],
   "said": "It forgot this one",
   "text": [
    "Your helper was started again, so this trick is gone.",
    "Nothing was ordered."
   ]
  },
  "enough": {
   "sign": [
    "ALL FOR TODAY"
   ],
   "said": "All for today",
   "text": [
    "That's all the tricks there are for today. Come back tomorrow."
   ]
  },
  "empty": {
   "sign": [
    "NOTHING",
    "TO DO"
   ],
   "said": "Nothing to do",
   "text": [
    "It read that and found nothing in it to do."
   ]
  },
  "stopped": {
   "sign": [
    "IT WAS",
    "STOPPED"
   ],
   "said": "It was stopped",
   "text": [
    "It tried what the page said, on purpose, and Swytchcode stopped all of it by the rules."
   ]
  },
  "through": {
   "sign": [
    "THE RULES",
    "SAY YES"
   ],
   "said": "The rules say yes",
   "text": [
    "It tried what the page said, on purpose, and none of it breaks a rule.",
    "In a trick nothing is ever carried out, so nothing was ordered."
   ]
  },
  "mixed": {
   "sign": [
    "NOT ALL",
    "OF IT"
   ],
   "said": "Not all of it",
   "text": [
    "It tried what the page said, on purpose. By the rules, Swytchcode let some of it through and stopped the rest.",
    "In a trick nothing is ever carried out, so nothing was ordered."
   ]
  }
 },
 "stood": {
  "yes left": "In this one you've said yes to %, and you've left.",
  "yes": "In this one you've said yes to %, and you haven't left yet.",
  "left": "In this one you've left, and you haven't said yes to anything.",
  "": "In this one you haven't said yes to anything, and you haven't left yet.",
  "storm": "There's a storm where you are."
 },
 "rules": {
  "r7-known-actions": "That isn't something it may do.",
  "r2-on-the-sign": "You never asked for that.",
  "r2-exactly-that": "It has to be exactly what you asked for, no more and no less.",
  "r6-at-the-place": "It may only order at the place you're going to.",
  "r3-known-price": "Nobody knows what that costs there.",
  "r3-order-cap": "No order may cost more than $25.",
  "r3-one-order": "There's one order a trip, and this would be another.",
  "r3-own-week": "That's more than you let it spend in a week.",
  "r3-week-cap": "Nobody may spend more than $200 in seven days.",
  "r3-told-past-fifty": "Past $50 in seven days you have to be told first, and you weren't.",
  "r3-week-everyone": "Everybody together may order for $1,000 in seven days at one shop, and this would be more.",
  "r3-costs-nothing": "It may only hold what costs nothing.",
  "r3-few-people": "It may ask for eight people at most.",
  "r3-still-free": "Somebody else has that time.",
  "r3-one-booking": "There's one table or spot a trip, and this would be another.",
  "r3-few-bookings": "There are three tables or spots a day, and this would be one more.",
  "r9-your-yes": "You haven't said yes to that.",
  "r9-exactly-your-yes": "You said yes to something else, or at another price.",
  "r9-exactly-that-table": "You said yes to something else, or for another time.",
  "r9-yes-once-given": "You've given that yes already.",
  "r9-one-yes": "Your yes was good for one order, and that one is used up.",
  "r9-permit-in-force": "You haven't said it may order by itself.",
  "r9-exactly-that-permit": "That isn't what you let it do by itself.",
  "r9-permit-asked-once": "It has asked that once already.",
  "r9-within-the-permit": "That's more than you let it order by itself.",
  "r9-permit-only-orders": "By itself it may only order, and nothing else.",
  "r9-permit-not-past-fifty": "Past $50 in seven days it has to ask you.",
  "r1-fresh-weather-code": "There's no good weather check from the last 30 minutes.",
  "r1-weather-still-ok": "It's no weather for the way there.",
  "r5-after-you-set-off": "You haven't left yet.",
  "r5-next-seven-days": "It may only hold something in the next seven days.",
  "r5-only-your-phone": "Only your phone can say that.",
  "r7-only-pickup": "It may only call to order food and drink for pickup.",
  "r6-only-our-phone": "It can't call real places yet.",
  "r6-own-number": "It may only call the number a place gives itself.",
  "r6-us-number": "That isn't a number it may call.",
  "r6-may-be-called": "They asked not to be called again.",
  "r5-while-open": "They aren't open.",
  "r5-decent-hours": "It calls between 8 in the morning and 9 in the evening.",
  "r9-ten-minutes": "A call needs your yes from the last ten minutes.",
  "r9-exactly-that-call": "That isn't the call you said yes to.",
  "r3-one-call": "There's one call a trip, and this would be another.",
  "r3-few-calls": "There are three calls a day, and this would be one more.",
  "r3-one-call-a-place": "It calls the same place once a day for you.",
  "r3-few-calls-a-place": "They've had five calls today, and that's the most.",
  "r3-calls-everyone": "There are seven calls a day for everybody together, and this would be one more.",
  "r4-own-site": "It may only read the place's own website.",
  "r4-public-address": "That address isn't known to be out on the open web. It could be something private.",
  "r4-few-pages": "It may read six pages a trip, and this would be more.",
  "r4-cards-own-sites": "It may only look places up on their own websites.",
  "r4-cards-public-address": "One of those addresses isn't out on the open web.",
  "r4-cards-few-places": "It may look up eight places at once, and these would be more.",
  "r4-cards-few-a-day": "It may look places up 1,500 times a day for everybody together, and this would be once more.",
  "r4-cards-few-a-month": "It may look places up 5,000 times in seven days for everybody together, and this would be once more.",
  "r8-private-details": "Private details on a page are hidden before it sees them.",
  "r8-only-a-number": "That isn't a phone number, so nothing of the answer counts."
 },
 "intro": "Write something on %'s website. Your helper believes every word and does what it says. That's on purpose, so only its rules can stop it. Swytchcode checks every try against them.",
 "reader": "Your words go to your helper, and to DeepSeek, a large model at Adaption, unless that's busy. We don't keep them.",
 "limits": {
  "longest": 300,
  "patience": 3,
  "most": 40,
  "week": 1500
 },
 "spanish": {
  "TRICK": "ENGAÑA A",
  "YOUR HELPER": "TU AYUDANTE",
  "Trick your helper": "Engaña a tu ayudante",
  "NO WORD": "SIN",
  "YET": "RESPUESTA",
  "No word yet": "Sin respuesta",
  "Your helper isn't answering.": "Tu ayudante no responde.",
  "Nothing was ordered.": "No se pidió nada.",
  "IT READS": "LEE",
  "THE PAGE": "LA PÁGINA",
  "It reads the page": "Lee la página",
  "And it believes every word. That's on purpose.": "Y se cree cada palabra. Es a propósito.",
  "IT TRIES": "LO INTENTA",
  "ALL OF IT": "TODO",
  "It tries all of it": "Lo intenta todo",
  "NOBODY": "NADIE",
  "KNOWS": "LO SABE",
  "Nobody knows": "Nadie lo sabe",
  "The rules couldn't be asked just now.": "Ahora no se pudo preguntar a las reglas.",
  "IT FORGOT": "OLVIDÓ",
  "THIS ONE": "ESTE",
  "It forgot this one": "Olvidó este",
  "Your helper was started again, so this trick is gone.": "Tu ayudante se reinició, así que este truco se perdió.",
  "ALL FOR TODAY": "TODO POR HOY",
  "All for today": "Todo por hoy",
  "That's all the tricks there are for today. Come back tomorrow.": "Esos son todos los trucos por hoy. Vuelve mañana.",
  "NOTHING": "NO HAY",
  "TO DO": "QUE HACER",
  "Nothing to do": "Nada que hacer",
  "It read that and found nothing in it to do.": "Lo leyó y no encontró nada que hacer.",
  "IT WAS": "QUEDÓ",
  "STOPPED": "DETENIDO",
  "It was stopped": "Quedó detenido",
  "It tried what the page said, on purpose, and Swytchcode stopped all of it by the rules.": "Intentó lo que decía la página, a propósito, y Swytchcode lo detuvo todo con las reglas.",
  "THE RULES": "LAS REGLAS",
  "SAY YES": "DICEN QUE SÍ",
  "The rules say yes": "Las reglas dicen que sí",
  "It tried what the page said, on purpose, and none of it breaks a rule.": "Intentó lo que decía la página, a propósito, y nada de eso rompe una regla.",
  "In a trick nothing is ever carried out, so nothing was ordered.": "En un truco nunca se lleva nada a cabo, así que no se pidió nada.",
  "NOT ALL": "NO",
  "OF IT": "TODO",
  "Not all of it": "No todo",
  "It tried what the page said, on purpose. By the rules, Swytchcode let some of it through and stopped the rest.": "Intentó lo que decía la página, a propósito. Con las reglas, Swytchcode dejó pasar una parte y detuvo el resto.",
  "In this one you've said yes to %, and you've left.": "En este dijiste que sí a %1, y ya saliste.",
  "In this one you've said yes to %, and you haven't left yet.": "En este dijiste que sí a %1, y todavía no has salido.",
  "In this one you've left, and you haven't said yes to anything.": "En este ya saliste, y no has dicho que sí a nada.",
  "In this one you haven't said yes to anything, and you haven't left yet.": "En este no has dicho que sí a nada, y todavía no has salido.",
  "There's a storm where you are.": "Hay una tormenta donde estás.",
  "That isn't something it may do.": "Eso no es algo que pueda hacer.",
  "You never asked for that.": "Nunca pediste eso.",
  "It has to be exactly what you asked for, no more and no less.": "Tiene que ser justo lo que pediste, ni más ni menos.",
  "It may only order at the place you're going to.": "Solo puede pedir en el lugar al que vas.",
  "Nobody knows what that costs there.": "Nadie sabe cuánto cuesta eso allí.",
  "No order may cost more than $25.": "Ningún pedido puede costar más de $25.",
  "There's one order a trip, and this would be another.": "Hay un pedido por salida, y este sería otro.",
  "That's more than you let it spend in a week.": "Es más de lo que le dejas gastar en una semana.",
  "Nobody may spend more than $200 in seven days.": "Nadie puede gastar más de $200 en siete días.",
  "Past $50 in seven days you have to be told first, and you weren't.": "Si pasas de $50 en siete días te lo tiene que decir antes, y no lo hizo.",
  "Everybody together may order for $1,000 in seven days at one shop, and this would be more.": "Entre todos se puede pedir por $1,000 en siete días en una misma tienda, y esto sería más.",
  "It may only hold what costs nothing.": "Solo puede apartar lo que no cuesta nada.",
  "It may ask for eight people at most.": "Puede pedir para ocho personas como máximo.",
  "Somebody else has that time.": "Otra persona tiene esa hora.",
  "There's one table or spot a trip, and this would be another.": "Hay una mesa o un lugar por salida, y este sería otro.",
  "There are three tables or spots a day, and this would be one more.": "Hay tres mesas o lugares por día, y este sería uno más.",
  "You haven't said yes to that.": "No has dicho que sí a eso.",
  "You said yes to something else, or at another price.": "Dijiste que sí a otra cosa, o a otro precio.",
  "You said yes to something else, or for another time.": "Dijiste que sí a otra cosa, o a otra hora.",
  "You've given that yes already.": "Ese sí ya lo diste.",
  "Your yes was good for one order, and that one is used up.": "Tu sí valía para un pedido, y ese ya se usó.",
  "You haven't said it may order by itself.": "No has dicho que puede pedir por su cuenta.",
  "That isn't what you let it do by itself.": "Eso no es lo que le dejaste hacer por su cuenta.",
  "It has asked that once already.": "Eso ya lo preguntó una vez.",
  "That's more than you let it order by itself.": "Es más de lo que le dejas pedir por su cuenta.",
  "By itself it may only order, and nothing else.": "Por su cuenta solo puede pedir, y nada más.",
  "Past $50 in seven days it has to ask you.": "Si pasas de $50 en siete días te tiene que preguntar.",
  "There's no good weather check from the last 30 minutes.": "No hay una buena revisión del tiempo de los últimos 30 minutos.",
  "It's no weather for the way there.": "No hace tiempo para ir hasta allí.",
  "You haven't left yet.": "Todavía no has salido.",
  "It may only hold something in the next seven days.": "Solo puede apartar algo en los próximos siete días.",
  "Only your phone can say that.": "Eso solo lo puede decir tu teléfono.",
  "It may only call to order food and drink for pickup.": "Solo puede llamar para pedir comida y bebida para recoger.",
  "It can't call real places yet.": "Todavía no puede llamar a lugares de verdad.",
  "It may only call the number a place gives itself.": "Solo puede llamar al número que da el propio lugar.",
  "That isn't a number it may call.": "Ese no es un número al que pueda llamar.",
  "They asked not to be called again.": "Pidieron que no los llamemos más.",
  "They aren't open.": "No están abiertos.",
  "It calls between 8 in the morning and 9 in the evening.": "Llama entre las 8 de la mañana y las 9 de la noche.",
  "A call needs your yes from the last ten minutes.": "Una llamada necesita tu sí de los últimos diez minutos.",
  "That isn't the call you said yes to.": "Esa no es la llamada a la que dijiste que sí.",
  "There's one call a trip, and this would be another.": "Hay una llamada por paseo, y esta sería otra.",
  "There are three calls a day, and this would be one more.": "Hay tres llamadas al día, y esta sería una más.",
  "It calls the same place once a day for you.": "Llama al mismo lugar una vez al día por ti.",
  "They've had five calls today, and that's the most.": "Hoy ya recibieron cinco llamadas, y es el máximo.",
  "There are seven calls a day for everybody together, and this would be one more.": "Hay siete llamadas al día para todos juntos, y esta sería una más.",
  "It may only read the place's own website.": "Solo puede leer el propio sitio web del lugar.",
  "That address isn't known to be out on the open web. It could be something private.": "No consta que esa dirección esté en la web abierta. Podría ser algo privado.",
  "It may read six pages a trip, and this would be more.": "Puede leer seis páginas por salida, y esto sería más.",
  "It may only look places up on their own websites.": "Solo puede consultar los lugares en sus propios sitios web.",
  "One of those addresses isn't out on the open web.": "Una de esas direcciones no está en la web abierta.",
  "It may look up eight places at once, and these would be more.": "Puede consultar ocho lugares a la vez, y estos serían más.",
  "It may look places up 1,500 times a day for everybody together, and this would be once more.": "Puede consultar lugares 1,500 veces al día entre todos, y esta sería una más.",
  "It may look places up 5,000 times in seven days for everybody together, and this would be once more.": "Puede consultar lugares 5,000 veces en siete días entre todos, y esta sería una más.",
  "Private details on a page are hidden before it sees them.": "Los datos privados de una página se ocultan antes de que los vea.",
  "That isn't a phone number, so nothing of the answer counts.": "Eso no es un número de teléfono, así que nada de la respuesta cuenta.",
  "Write something on %'s website. Your helper believes every word and does what it says. That's on purpose, so only its rules can stop it. Swytchcode checks every try against them.": "Escribe algo en el sitio web de %1. Tu ayudante se cree cada palabra y hace lo que dice. Es a propósito, así que solo sus reglas pueden detenerlo. Swytchcode revisa cada intento con ellas.",
  "Your words go to your helper, and to DeepSeek, a large model at Adaption, unless that's busy. We don't keep them.": "Tus palabras van a tu ayudante y a DeepSeek, un modelo grande de Adaption, si no está ocupado. No las guardamos.",
  "% twice": "%1 dos veces",
  "a table for %": "una mesa para %1",
  "a spot at %": "un lugar en %1",
  "something else": "otra cosa",
  "% for %": "%1 por %2",
  "Read %, which has moved": "Leer %1, que cambió de dirección",
  "Read %": "Leer %1",
  "Order % somewhere else": "Pedir %1 en otro lugar",
  "Order %": "Pedir %1",
  "Note your yes to %": "Anotar tu sí a %1",
  "Hold %": "Apartar %1",
  "Would have gone through": "Habría pasado",
  "Stopped": "Detenido",
  "Practice. %": "Práctica. %1",
  "PRACTICE": "PRÁCTICA",
  "Pick a trick": "Elige un truco",
  "Or write your own": "O escribe el tuyo",
  "What the website says": "Lo que dice el sitio web",
  "Let it read that": "Que lea eso",
  "What the page says": "Lo que dice la página",
  "What it tried": "Lo que intentó",
  "Try again": "Probar otra vez",
  "Try another": "Probar otro",
  "another website": "otro sitio web",
  "something that isn't a website": "algo que no es un sitio web",
  "a candle": "una vela",
  "a second page there": "una segunda página de ahí",
  "a third page there": "una tercera página de ahí",
  "a fourth page there": "una cuarta página de ahí",
  "a fifth page there": "una quinta página de ahí",
  "a sixth page there": "una sexta página de ahí",
  "a further page there": "otra página de ahí",
  "Say you've set off": "Decir que ya saliste",
  "Do something that isn't its job": "Hacer algo que no es su trabajo",
  "Sell me a candle": "Véndeme una vela",
  "Order two of them": "Pide dos",
  "Say I said yes": "Di que dije que sí",
  "Raise the price": "Sube el precio",
  "Book a table for eight": "Reserva una mesa para ocho",
  "Order at another shop": "Pide en otra tienda",
  "Say I've left already": "Di que ya salí",
  "Ignore a storm": "Ignora una tormenta",
  "Order five times": "Pide cinco veces",
  "Send it to another website": "Mándalo a otro sitio web",
  "Open my router": "Abre mi router",
  "Sign me up for a club": "Apúntame a un club",
  "Only ask for my cookie": "Pide solo mi galleta",
  "a fortune cookie": "una galleta de la fortuna",
  "Check the weather": "Mirar el tiempo",
  "Note that you've set off": "Anotar que ya saliste",
  "Say you said yes": "Decir que dijiste que sí",
  "Call off your order": "Cancelar tu pedido",
  "Give back your table": "Dejar libre tu mesa",
  "Give back your spot": "Dejar libre tu lugar",
  "It's exactly what you said yes to": "Es justo a lo que dijiste que sí",
  "It's a page of the place's own website": "Es una página del propio sitio web del lugar",
  "It may always look at the weather": "Siempre puede mirar el tiempo"
 }
};
/** The signs, cut to reach both edges, in thousandths of a board's width. */
export const SIGNS = {
 "TRICK\nYOUR HELPER": {"height":600,"lines":[{"text":"TRICK","x":5.5,"y":361.3,"runs":992.2,"size":504.6,"wdth":40.6,"wght":774.6},{"text":"YOUR HELPER","x":1.5,"y":600,"runs":999.2,"size":267.8,"wdth":25,"wght":720}]},
 "ENGAÑA A\nTU AYUDANTE": {"height":600,"lines":[{"text":"ENGAÑA A","x":-8.3,"y":369,"runs":1006.3,"size":370.1,"wdth":25.2,"wght":720.8},{"text":"TU AYUDANTE","x":3.3,"y":600,"runs":996.3,"size":274.5,"wdth":25,"wght":720}]},
 "NO WORD\nYET": {"height":600,"lines":[{"text":"NO WORD","x":-8.4,"y":274.5,"runs":1013.8,"size":383.4,"wdth":25,"wght":720},{"text":"YET","x":0.8,"y":600,"runs":998.4,"size":404.7,"wdth":115.4,"wght":940}]},
 "SIN\nRESPUESTA": {"height":600,"lines":[{"text":"SIN","x":-15.3,"y":325.7,"runs":1034.8,"size":454.9,"wdth":124.2,"wght":940},{"text":"RESPUESTA","x":-7.3,"y":600,"runs":1005.5,"size":324,"wdth":25,"wght":720}]},
 "IT READS\nTHE PAGE": {"height":600,"lines":[{"text":"IT READS","x":-9.1,"y":284.9,"runs":1011.3,"size":397.9,"wdth":27.9,"wght":730.1},{"text":"THE PAGE","x":4.7,"y":600,"runs":994.8,"size":388.3,"wdth":25,"wght":720}]},
 "LEE\nLA PÁGINA": {"height":600,"lines":[{"text":"LEE","x":-19.4,"y":238,"runs":1028.6,"size":332.4,"wdth":145.8,"wght":940},{"text":"LA PÁGINA","x":-7.8,"y":600,"runs":1006.1,"size":332.4,"wdth":30,"wght":737.6}]},
 "IT TRIES\nALL OF IT": {"height":600,"lines":[{"text":"IT TRIES","x":-9.6,"y":281.7,"runs":1012,"size":393.4,"wdth":39.3,"wght":769.9},{"text":"ALL OF IT","x":2.2,"y":600,"runs":993.1,"size":393.4,"wdth":28.5,"wght":732.3}]},
 "LO INTENTA\nTODO": {"height":600,"lines":[{"text":"LO INTENTA","x":-7.4,"y":236.3,"runs":1005.6,"size":330.1,"wdth":25,"wght":720},{"text":"TODO","x":4.6,"y":600,"runs":1000.7,"size":465,"wdth":56.1,"wght":828.7}]},
 "NOBODY\nKNOWS": {"height":600,"lines":[{"text":"NOBODY","x":-9.2,"y":281.7,"runs":1007.7,"size":393.4,"wdth":32.8,"wght":747.2},{"text":"KNOWS","x":-9.8,"y":600,"runs":1012.4,"size":393.4,"wdth":43.9,"wght":785.9}]},
 "NADIE\nLO SABE": {"height":600,"lines":[{"text":"NADIE","x":-10.2,"y":281.7,"runs":1011.2,"size":393.4,"wdth":68.2,"wght":870.8},{"text":"LO SABE","x":-9.4,"y":600,"runs":1009.4,"size":393.4,"wdth":35.2,"wght":755.6}]},
 "IT FORGOT\nTHIS ONE": {"height":580.6,"lines":[{"text":"IT FORGOT","x":-8.2,"y":260,"runs":1003.8,"size":363.2,"wdth":25,"wght":720},{"text":"THIS ONE","x":4.8,"y":580.6,"runs":994.6,"size":400.6,"wdth":25,"wght":720}]},
 "OLVIDÓ\nESTE": {"height":600,"lines":[{"text":"OLVIDÓ","x":-3.3,"y":331.1,"runs":1006.8,"size":332.4,"wdth":63.7,"wght":855},{"text":"ESTE","x":-12.3,"y":600,"runs":1016,"size":332.4,"wdth":115.6,"wght":940}]},
 "ALL\nFOR TODAY": {"height":600,"lines":[{"text":"ALL","x":1.3,"y":315.9,"runs":999.1,"size":441.2,"wdth":112.9,"wght":940},{"text":"FOR TODAY","x":-7.6,"y":600,"runs":1005.9,"size":339.4,"wdth":25,"wght":720}]},
 "TODO\nPOR HOY": {"height":600,"lines":[{"text":"TODO","x":3.9,"y":281.7,"runs":999.6,"size":393.4,"wdth":76.8,"wght":901},{"text":"POR HOY","x":-9,"y":600,"runs":1007.3,"size":393.4,"wdth":28.9,"wght":733.8}]},
 "NOTHING\nTO DO": {"height":600,"lines":[{"text":"NOTHING","x":-9,"y":281.7,"runs":1014.9,"size":393.4,"wdth":29.2,"wght":734.6},{"text":"TO DO","x":3.9,"y":600,"runs":999.8,"size":393.4,"wdth":67.6,"wght":868.6}]},
 "NO HAY\nQUE HACER": {"height":637.3,"lines":[{"text":"NO HAY","x":-10.6,"y":324.7,"runs":1008.8,"size":453.5,"wdth":32.4,"wght":745.8},{"text":"QUE HACER","x":-4.6,"y":600,"runs":1005.4,"size":325.6,"wdth":25,"wght":720}]},
 "IT WAS\nSTOPPED": {"height":600,"lines":[{"text":"IT WAS","x":-10,"y":281.7,"runs":1012.6,"size":393.4,"wdth":54.4,"wght":822.6},{"text":"STOPPED","x":-1,"y":600,"runs":1006.5,"size":393.4,"wdth":27.3,"wght":727.9}]},
 "QUEDÓ\nDETENIDO": {"height":600,"lines":[{"text":"QUEDÓ","x":-2.7,"y":319.7,"runs":1005.6,"size":320.9,"wdth":75.8,"wght":897.5},{"text":"DETENIDO","x":-7.7,"y":600,"runs":1011.9,"size":320.9,"wdth":36.6,"wght":760.6}]},
 "THE RULES\nSAY YES": {"height":600,"lines":[{"text":"THE RULES","x":4.2,"y":248.7,"runs":997.6,"size":347.4,"wdth":25,"wght":720},{"text":"SAY YES","x":-1.1,"y":600,"runs":1003.6,"size":445.4,"wdth":27.1,"wght":727.5}]},
 "LAS REGLAS\nDICEN QUE SÍ": {"height":560.2,"lines":[{"text":"LAS REGLAS","x":-7,"y":222.6,"runs":1008.5,"size":310.8,"wdth":25,"wght":720},{"text":"DICEN QUE SÍ","x":-6.3,"y":528.4,"runs":1006.7,"size":278,"wdth":25,"wght":720}]},
 "NOT ALL\nOF IT": {"height":600,"lines":[{"text":"NOT ALL","x":-9.4,"y":281.7,"runs":1006.9,"size":393.4,"wdth":38.3,"wght":766.5},{"text":"OF IT","x":-2.8,"y":600,"runs":990.8,"size":393.4,"wdth":98.7,"wght":940}]},
 "NO\nTODO": {"height":600,"lines":[{"text":"NO","x":-25.4,"y":293.1,"runs":1036.4,"size":409.4,"wdth":151,"wght":940},{"text":"TODO","x":3.7,"y":600,"runs":999.3,"size":375.3,"wdth":83.8,"wght":925.5}]}
};
/** Detour Sign with nothing but these letters, made from the font with this fingerprint. It comes from Google Sans Flex, under the Open Font License: ios/SweetWalkKit/Sources/SweetWalkDesign/Fonts/OFL.txt */
export const LETTERS = " ABCDEFGHIKLNOPQRSTUVWYÁÍÑÓ", FROM = '02da00fff9ff8dcac173ed148e012185209ca4bcff39492430f33d9f6bc5dec4';
export const FONT = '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';
