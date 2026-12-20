extends RefCounted

# Hanya URL HTTPS tanpa kredensial atau karakter kontrol yang dipakai HTTPRequest.
static func is_https(url: String) -> bool:
	if not url.begins_with("https://") or "\\" in url:
		return false
	for i in range(url.length()):
		var code := url.unicode_at(i)
		if code <= 32 or code == 127:
			return false
	var pattern := RegEx.create_from_string("^https://([^/?#]+)(/[^?#]*)?(\\?[^#]*)?$")
	var found := pattern.search(url)
	if found == null:
		return false
	var authority := found.get_string(1)
	# Tolak userinfo dan nama host yang ambigu; dukung IPv6 dalam tanda kurung.
	var host_pattern := RegEx.create_from_string("^(?:[A-Za-z0-9.-]+|\\[[0-9a-fA-F:.]+\\])(?::[0-9]{1,5})?$")
	if host_pattern.search(authority) == null:
		return false
	var port_sep := authority.rfind(":")
	if port_sep != -1 and (not authority.begins_with("[") or port_sep > authority.rfind("]")):
		var port := int(authority.substr(port_sep + 1))
		if port < 1 or port > 65535:
			return false
	return true

static func normalize(url: String) -> String:
	if not is_https(url):
		return ""
	# Parser HTTPRequest membutuhkan slash sebelum query pada URL tanpa path.
	var query_at := url.find("?", 8)
	var slash_at := url.find("/", 8)
	if query_at >= 0 and (slash_at < 0 or query_at < slash_at):
		return url.substr(0, query_at) + "/" + url.substr(query_at)
	return url

static func resolve(base: String, location: String) -> String:
	base = normalize(base)
	if base.is_empty():
		return ""
	# Fragmen tidak dikirim ke server.
	var target := location.strip_edges()
	var fragment := target.find("#")
	if fragment >= 0:
		target = target.substr(0, fragment)
	if target.is_empty():
		return ""
	if target.begins_with("//"):
		target = "https:" + target
	elif target.to_lower().begins_with("https://"):
		target = "https://" + target.substr(8)
	else:
		# Skema lain, termasuk http: dan varian huruf besar, tidak boleh diikuti.
		var scheme := RegEx.create_from_string("^[A-Za-z][A-Za-z0-9+.-]*:")
		if scheme.search(target) != null:
			return ""
		var slash := base.find("/", 8)
		var origin := base if slash == -1 else base.substr(0, slash)
		var path := "/" if slash == -1 else base.substr(slash)
		path = path.get_slice("?", 0)
		if target.begins_with("/"):
			target = origin + target
		elif target.begins_with("?"):
			target = origin + path + target
		else:
			target = origin + path.substr(0, path.rfind("/") + 1) + target
		# Normalisasi segmen path relatif tanpa mengubah query bertanda tangan.
		var query_at := target.find("?", origin.length())
		var query := "" if query_at < 0 else target.substr(query_at)
		var raw_path := target.substr(origin.length()) if query_at < 0 else target.substr(origin.length(), query_at - origin.length())
		var segments: Array[String] = []
		var split_segments := raw_path.split("/", true)
		for index in range(1, split_segments.size()):
			var segment := split_segments[index]
			if segment == ".":
				continue
			if segment == "..":
				if not segments.is_empty():
					segments.pop_back()
			else:
				segments.append(segment)
		var clean_path := "/" + "/".join(segments)
		if (raw_path.ends_with("/") or raw_path.ends_with("/.") or raw_path.ends_with("/..")) and not clean_path.ends_with("/"):
			clean_path += "/"
		target = origin + clean_path + query
	return normalize(target)

static func location_header(headers: PackedStringArray) -> String:
	var location := ""
	var found := false
	for header in headers:
		var colon := header.find(":")
		if colon > 0 and header.substr(0, colon).strip_edges().to_lower() == "location":
			if found:
				return ""
			found = true
			location = header.substr(colon + 1).strip_edges()
	return location
