# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One Mise-sized dish for the bag, galley and counter. Only plate() uploads it.

const _SVG := """<svg xmlns="http://www.w3.org/2000/svg" width="512" height="320" viewBox="0 0 512 320">
<defs>
  <linearGradient id="kiln" x1="0%" y1="0%" x2="0%" y2="100%">
    <stop offset="0" stop-color="#cc7733"/>
    <stop offset=".57" stop-color="#b95a26"/>
    <stop offset=".88" stop-color="#944021"/>
    <stop offset="1" stop-color="#70331f"/>
  </linearGradient>
  <radialGradient id="crust" cx="38%" cy="31%" r="73%">
    <stop offset="0" stop-color="#ffc766"/>
    <stop offset=".46" stop-color="#f1a140"/>
    <stop offset=".8" stop-color="#d97629"/>
    <stop offset="1" stop-color="#b55324"/>
  </radialGradient>
  <linearGradient id="crumb" x1="0%" y1="65%" x2="76%" y2="0%">
    <stop offset=".36" stop-color="#fff1b9"/>
    <stop offset=".61" stop-color="#ffda83"/>
    <stop offset=".83" stop-color="#e78b32"/>
  </linearGradient>
</defs>

<!-- Glazed rim, shallow well and reflected light on the lip. -->
<ellipse cx="256" cy="201" rx="240" ry="57" fill="#36281c" fill-opacity=".21"/>
<ellipse cx="256" cy="161" rx="240" ry="146" fill="#ded8cb"/>
<ellipse cx="256" cy="157" rx="240" ry="144" fill="#fbf8f3"/>
<ellipse cx="256" cy="164" rx="179" ry="107" fill="#eee8dc"/>
<ellipse cx="256" cy="158" rx="176" ry="104" fill="#f9f6ef"/>
<path d="M51 127 C70 81 131 49 203 36 M405 256 Q421 248 432 237"
    fill="none" stroke="#ffffff" stroke-width="8" stroke-linecap="round"/>

<g transform="rotate(-11 256 152)">
  <ellipse cx="266" cy="181" rx="177" ry="67" fill="#793e24" fill-opacity=".12"/>
  <ellipse cx="262" cy="182" rx="161" ry="51" fill="#68301a" fill-opacity=".22"/>

  <!-- The rounded shoulders turn into a narrow, dark oven floor crust. -->
  <path fill="url(#kiln)" d="M83 152 C83 127 99 104 125 91 Q149 79 183 77
    Q214 65 253 69 Q288 63 325 73 Q361 75 389 94 C414 109 428 134 427 157
    C427 181 409 196 384 205 C353 217 307 220 263 220 L218 220
    C170 219 135 215 111 201 Q81 183 83 152Z"/>
  <path fill="#d7742c" d="M92 164 Q109 185 139 190 L159 197 L183 198
    Q215 207 273 205 L298 207 L313 204 Q365 201 402 185 Q381 202 335 208
    L319 209 L305 213 Q253 217 202 213 L186 210 Q106 205 92 164Z"/>
  <path fill="url(#crust)" d="M84 151 C85 127 101 104 126 92 Q149 80 184 78
    Q214 66 253 70 Q288 64 325 74 Q361 76 389 95 C407 107 419 125 421 144
    C422 165 395 179 370 184 Q346 193 303 193 Q265 201 214 196
    Q173 198 144 187 C109 182 83 171 84 151Z"/>
  <path fill="#ffc563" d="M87 154 Q86 118 128 96 Q108 111 102 127 L98 130
    Q91 148 96 163Z M113 188 Q127 195 153 199 L176 204 Q135 202 113 188Z"/>

  <!-- Flour follows the arch of the loaf, breaking up at the shoulders. -->
  <path fill="#fff0c2" fill-opacity=".49" d="M105 132 Q120 107 149 95 L139 96
    Q170 81 202 84 L186 90 L192 90 Q173 95 158 108 L154 105 Q126 113 105 132Z
    M178 103 Q198 80 236 76 L230 81 L249 79 Q217 91 200 117 L202 107 L189 114
    L194 103Z M252 89 Q271 72 303 76 L294 82 Q272 89 262 104 L264 95 L254 101Z
    M325 86 Q349 82 376 100 L369 99 L389 116 Q359 100 344 103 L351 98Z"/>
  <path fill="#fff5d6" fill-opacity=".74" d="M115 115 Q126 100 149 96 L141 102Z
    M161 91 L168 86 L178 86 L169 90Z M189 102 Q202 86 215 86 L207 92Z
    M268 85 Q277 77 294 77 L284 82Z M345 90 L357 92 L362 96Z"/>

  <!-- Three hand-scored openings. The raised far lips shade the crumb. -->
  <path fill="#a3471e" d="M126 100 C143 89 164 98 181 117 Q201 142 199 172
    L188 164 L173 157 Q156 144 150 128 Q143 111 126 100Z
    M204 83 C226 73 251 86 267 109 Q285 135 283 169 Q270 164 257 151
    L248 147 Q229 126 225 110 Q217 92 204 83Z
    M288 78 Q324 69 347 103 Q364 125 363 157 Q332 146 315 116 Q303 89 288 78Z"/>
  <path fill="url(#crumb)" d="M128 101 Q148 99 164 113 L169 114 Q187 134 190 152
    L195 167 Q175 160 164 147 L163 143 L158 141 Q149 130 145 119Z"/>
  <path fill="url(#crumb)" d="M206 84 Q228 82 247 101 L250 107 L255 109 Q272 131 278 164
    L259 152 L249 149 Q238 140 230 121 L225 116 Q220 97 206 84Z"/>
  <path fill="url(#crumb)" d="M290 79 Q314 80 331 100 L337 104 Q351 122 354 141 L359 152
    Q340 145 329 134 L328 130 Q314 119 310 105 L306 103 Q303 91 290 79Z"/>
  <path fill="#fff3c6" d="M132 106 Q139 110 152 127 L154 132 L161 139
    Q172 155 190 164 Q168 159 155 142Z M210 89 Q222 98 230 116 L236 120
    Q251 147 271 159 Q252 154 241 141 L232 135 L230 128 L225 124Z
    M296 87 Q307 96 316 114 L325 122 L328 130 L351 148 Q334 145 316 126Z"/>
  <path fill="#d88731" d="M154 116 l7 3 3 7 -6 -3Z M172 141 l6 3 2 5 -5 -2Z
    M239 110 l6 4 2 6 -5 -1Z M251 128 l7 5 -3 3 -4 -3Z M262 141 l4 3 -1 4 -4 -4Z
    M320 101 l7 5 2 6 -5 -3Z M336 124 l6 4 1 5 -6 -5Z"/>

  <!-- Toasted blisters and the last dusting of flour. -->
  <path fill="#a54a20" fill-opacity=".75" d="M107 158 q8 -5 11 3 q-9 3 -11 -3Z
    M132 173 q8 -4 14 2 q-11 3 -14 -2Z M158 168 l7 2 -3 3 -6 -2Z
    M206 180 q9 -6 16 0 q-9 6 -16 0Z M232 165 l7 1 -2 4 -6 -2Z
    M277 184 q11 -7 19 -1 q-13 5 -19 1Z M314 168 q7 -5 11 1 q-7 4 -11 -1Z
    M368 170 l11 -5 -3 5 -9 3Z M385 145 q7 -9 12 -5 q-5 8 -12 5Z"/>
  <g fill="#fff3ce" fill-opacity=".86">
    <circle cx="114" cy="134" r="2.6"/><circle cx="121" cy="129" r="1.4"/>
    <circle cx="127" cy="140" r="2"/><circle cx="136" cy="122" r="2.7"/>
    <circle cx="174" cy="98" r="1.5"/><circle cx="182" cy="103" r="2.4"/>
    <circle cx="199" cy="121" r="3"/><circle cx="194" cy="129" r="1.6"/>
    <circle cx="210" cy="114" r="1.8"/><circle cx="213" cy="137" r="2.2"/>
    <circle cx="248" cy="90" r="2.5"/><circle cx="269" cy="106" r="2"/>
    <circle cx="281" cy="98" r="3"/><circle cx="288" cy="94" r="1.5"/>
    <circle cx="293" cy="115" r="2.5"/><circle cx="301" cy="119" r="1.4"/>
    <circle cx="346" cy="98" r="2"/><circle cx="356" cy="108" r="2.7"/>
    <circle cx="365" cy="114" r="1.5"/><circle cx="381" cy="119" r="2"/>
  </g>
</g>
</svg>"""

static var _plate: Texture2D


static func plate() -> Texture2D:
	if _plate == null:
		var image := _rasterize()
		if image != null:
			_plate = ImageTexture.create_from_image(image)
	return _plate


static func _rasterize() -> Image:
	var image := Image.new()
	var error := image.load_svg_from_string(_SVG)
	if error != OK:
		push_error("Bread plate SVG: "+error_string(error))
		return null
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return image
