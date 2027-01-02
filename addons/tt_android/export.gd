@tool
extends EditorExportPlugin
## The ads SDK adds permissions for the advertising ID and for ad measurement/interest topics.
## The game treats every player as a child, so none of them may be in the app (Google Play Families policy).

const REMOVE := [
	"com.google.android.gms.permission.AD_ID",
	"android.permission.AD_ID",
	"android.permission.ACCESS_ADSERVICES_AD_ID",
	"android.permission.ACCESS_ADSERVICES_ATTRIBUTION",
	"android.permission.ACCESS_ADSERVICES_TOPICS",
	"android.permission.ACCESS_ADSERVICES_CUSTOM_AUDIENCE",
]

func _get_name() -> String:
	return "ThrottleTrailsAndroid"

func _supports_platform(platform: EditorExportPlatform) -> bool:
	return platform is EditorExportPlatformAndroid

func _get_android_manifest_element_contents(_platform: EditorExportPlatform, _debug: bool) -> String:
	var out := ""
	for p in REMOVE:
		out += "<uses-permission android:name=\"%s\" tools:node=\"remove\" />\n" % p
	return out
