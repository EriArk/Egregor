# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const L=preload("../game_language.gd")
const COPY:={
 "tisa_from":"Tisa",
 "tisa_subject":"By the window",
 "tisa":"I got the window seat! Thank you. All my life I’ve watched the clock to catch the ferry. Now I’m catching the ferry to watch the clock.",
 "nox_from":"Nox",
 "nox_subject":"Those last five seconds",
 "nox":"Thanks for the readings. I marked the last five seconds ‘Nothing’. Rue looked over my shoulder. “Is the red hand on holiday, Nox?” The institute’s copy says ‘No ferry’.",
 "rider_from":"Unsigned",
 "rider_subject":"About the bench",
 "rider":"I’ve got my glasses case back, Captain. Thank you! Did anyone put something else under that leg? The minute somebody sits down by the window, everybody at the other end of the bench gets up.",
 "ask":"Captain, who do you think we should tell about that clock in the hall? — Ors",
 "public":"Publish tour window",
 "private":"Keep it between us",
 "science":"Send to institute",
 "public_check":"Other captains and the tour operator will see only the time window for tours. The regular ferry will run as usual.",
 "private_check":"Nothing will be sent. You can ask Ors about a lost item.",
 "science_check":"The institute will get the readings without any names. Only authorised staff will see them.",
 "approve":"Confirm",
 "back":"Back",
 "case":"Whose ticket? No name on the stub. Hang on, let me look in my drawer… Here! The attendant in the old hall pulled this glasses case out from under a bench leg. Nobody ever came for it.",
 "note":"I’m writing from Glass Atoll. Has anyone handed in a glasses case? I left mine under the short leg of the bench by the window. It’s lined with a shirt cuff, buttonhole and all.",
 "lining":"So that’s a buttonhole! I nearly sewed it shut. Right bench, too. We never told a soul which leg was short.",
 "hand":"Take the parcel",
 "receipt":"I’ll hand the parcel to the crew when I board the Iris at Meridian Rift for Glass Atoll.",
 "return":"Send on return trip",
 "taken":"The Iris crew have it. Straight from Meridian Rift to Glass Atoll. Window seat, of course!"
}

static func t(key:String)->String:
 return L.t(COPY[key],"meridian-letters")
