# SPDX-License-Identifier: GPL-3.0-or-later
extends "catalog.gd"
const Call = preload("../tidelands/call.gd")
const Cards = preload("../tidelands/phrases.gd")


static func describe(f, book, entry: Dictionary) -> void:
	var biome: String = entry.habitat.biome
	var food = book.Suppers.Recipe
	var host: String = food.occupation(entry)
	match f.job:
		E.LETTER: _letter(f, food, biome, host, entry, book.suppers.flavour(f.id))
		E.SIGNAL: _signal(f, book, biome, entry.habitat.seed)
		E.DISPATCH: _dispatch(f, book, entry, food.meal(biome))


static func _letter(f, food, biome: String, host: String, entry: Dictionary, chosen: int) -> void:
	var author: String = food.t(food.COMPANY[host])
	var quote: String = food.t(food.MEET[host])
	var favourite: int = food.favourite(f.id, biome)
	var house: String = food.mix(biome, favourite)
	var blend: String = food.mix(biome, chosen)
	var shelf := [author + "  ·  " + food.t(food.FLAVOURS[favourite])]
	var others := []
	var kettles := [t("Served") + "  ·  " + blend]
	var wrong := []
	for i in 3:
		var name: String = food.mix(biome, i)
		shelf.append(food.t(food.FLAVOURS[i]) + "   →   " + name)
		kettles.append(name + "   ·   %d °C" % food.degrees(f.id, i))
		if i != favourite:
			others.append(author + "  ·  " + name)
		if i != chosen:
			wrong.append("%d °C" % food.degrees(f.id, i))
	f.verify(t("Which blend is the house favourite?"), shelf, author + "  ·  " + house, others)
	f.verify(t("How hot was the water for the cup you served?"), kettles, "%d °C" % food.degrees(f.id, chosen), wrong)
	f.leaf(t("Village voices"), author, ["“" + quote + "”", food.meal(biome)], {"cup": favourite})
	f.leaf(food.t("House blend"), house, [food.meal(biome), house, food.request(f.id, favourite)], {"cup": favourite})
	f.leaf(t("Served"), blend, [food.request(f.id, chosen), food.first_taste(f.id, entry, chosen)], {"cup": chosen})


static func _signal(f, book, biome: String, seed_value: int) -> void:
	var tides = book.Tides
	var song := Call.new()
	song.open(seed_value)
	var notes := []
	for n in song.notes:
		notes.append(tides.t(Call.MARKS[n]))
	var phrase := " → ".join(notes)
	var left: String = notes[0] + " → " + notes[1]
	var right: String = notes[1] + " → " + notes[2]
	f.verify(t("The two fragments share a note. Piece the call together."), ["1–2   " + left, "2–3   " + right], phrase,
			[left + " → " + notes[1], notes[1] + " → " + right])
	var spared: bool = book.tides.phase(f.id) == tides.NURSERY
	var stock: String = book.t(book.Hold.GOODS[tides.FIND[biome]][0])
	var choice: String = tides.t("Shelter the young" if spared else "Keep the shed shell")
	var outcome: String = tides.t("The young have a nursery" if spared else "A shed shell became a supply")
	var photo: bool = book.album.includes(f.id)
	var below: bool = book.springs.value(f.id) == book.Springs.BOTH
	var evidence: String = book.Springs.t("Water and stone sing together") if below else book.Album.t(book.Album.TRACKS[biome][0])
	var result: String = tides.t("The young stay here") if spared else stock + " ×1"
	f.verify(t("What came of your choice at the tide pool?"), [evidence, choice], result, [stock + " ×1" if spared else tides.t("The young stay here")])
	f.leaf(tides.t(Cards.SHELLS[biome]), phrase, [phrase, outcome, result], {"notes": Array(song.notes)})
	if photo:
		var track: Array = book.Album.TRACKS[biome]
		f.leaf(book.Album.t(track[0]), t("Album"), [book.Album.t(track[1])], {"photo": biome})
	if below:
		var spring = book.Springs
		f.leaf(spring.t("Water and stone"), spring.t("Underground spring"),
				[spring.t("The stone hums. Follow the sound of water."), spring.t("Follow the lights back to the entrance.")])


static func _dispatch(f, book, entry: Dictionary, dish: String) -> void:
	var guests = book.Passengers
	var person: String = guests.caption(book, f.id)
	var start: String = book.address(book.passengers.records[f.id])
	var finish: String = book.address(f.id)
	var route := start + " → " + finish
	var welcome: String = guests.t(guests.WELCOME[guests.role(book, f.id)])
	var offer: Array = guests.exchange(book, entry, f.id)
	var incoming: String = book.t(book.Hold.GOODS[offer[0]][0])
	var extra: String = book.t(book.Hold.GOODS[offer[1]][0])
	var normal: String = book.t(book.Hold.GOODS[book.goods_for(entry)[1]][0])
	f.verify(t("Which way did the guest travel?"), [person, t("From") + "  " + start, dish + "  ·  " + finish], route, [finish + " → " + start])
	f.verify(t("Which trade did the guest offer?"), [t("Quay") + "  ·  " + book.exchange(entry), person + "  ·  " + extra],
			incoming + " → " + extra, [extra + " → " + incoming, incoming + " → " + normal])
	f.leaf(t("Letters from the quay"), person, [person, "“" + welcome + "”", dish], {"route": [start, finish]})
	f.leaf(t("Packing list"), incoming + " ×1", [t("Quay"), book.exchange(entry), person, incoming + " ×1   →   " + extra + " ×1"])
