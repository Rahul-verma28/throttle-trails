extends Node
## Every ad in the game goes through here, so the rules live in one place.
##
##   rewarded      "x2 COINS" on the results screen: always the player's choice
##   interstitial  after NEXT, between levels only, with strict limits (see _break_due)
##
## The game appeals to children too, so every player is treated as a child: G-rated, non-personalised ads, and the
## advertising-ID permissions are removed (addons/tt_android). Never show an ad at launch or during a ride.
## The privacy policy (website/privacy.html) describes exactly this: change both together.

# Google's public test units. Debug builds always use them, so our own testing never touches real ads.
const TEST := {"rewarded": "ca-app-pub-3940256099942544/5224354917", "interstitial": "ca-app-pub-3940256099942544/1033173712"}
const REAL := {"rewarded": "ca-app-pub-9206798746776764/2874408754", "interstitial": "ca-app-pub-9206798746776764/4303040490"}

const BREAK_FROM_LEVEL := 7       # of world 1; new players never see a break ad
const BREAK_EVERY := 3            # finished levels between two break ads
const BREAK_GAP := 240.0          # seconds between two break ads
const AFTER_REWARDED_GAP := 180.0 # seconds without a break ad after the player chose a video

signal _closed

var _on := false                  # the AdMob plugin is there and started
var _fake := false                # --fake-ads: try the flow on a PC
var _ad := {"rewarded": null, "interstitial": null}
var _loading := {"rewarded": false, "interstitial": false}
var _callbacks := {}              # kept here so they live as long as the ad that calls them
var _showing := ""                 # the kind of ad on screen, or ""
var _earned := false
var _finished_since := 0
var _last_break := -1e9
var _last_rewarded := -1e9

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fake = OS.is_debug_build() and OS.get_cmdline_user_args().has("--fake-ads")
	if OS.get_name() == "Android" and Engine.has_singleton("PoingGodotAdMob"):
		_start()

func _now() -> float:
	return Time.get_ticks_msec() / 1000.0

func _unit(kind: String) -> String:
	return TEST[kind] if OS.is_debug_build() or REAL[kind] == "" else REAL[kind]

# --- what the game calls ------------------------------------------------------

func busy() -> bool:
	return _showing != ""

## Is a video ready right now? The button only shows when it is.
func rewarded_ready() -> bool:
	return _showing == "" and (_fake or (_on and _ad.rewarded != null))

## Shows the video. True only if the player earned the reward.
func rewarded() -> bool:
	if not rewarded_ready():
		return false
	if _fake:
		await get_tree().create_timer(0.4).timeout
		_last_rewarded = _now()
		return true
	_earned = false
	var l := OnUserEarnedRewardListener.new()
	l.on_user_earned_reward = func(_item: RewardedItem) -> void: _earned = true
	_callbacks.reward = l
	_showing = "rewarded"
	_ad.rewarded.show(l)
	await _closed
	_last_rewarded = _now()
	return _earned

## Call when a level is finished (not for bots).
func level_finished() -> void:
	_finished_since += 1
	refill()

## Call before the next level starts. Returns at once when no break ad is due or ready.
func maybe_break(world: int, level: int) -> void:
	if not _on or _showing != "" or _ad.interstitial == null or not _break_due(world, level):
		return
	_showing = "interstitial"
	_ad.interstitial.show()
	await _closed
	_last_break = _now()
	_finished_since = 0

func _break_due(world: int, level: int) -> bool:
	return (world > 0 or level + 1 >= BREAK_FROM_LEVEL) and _finished_since >= BREAK_EVERY \
		and _now() - _last_break >= BREAK_GAP and _now() - _last_rewarded >= AFTER_REWARDED_GAP

## Loads whatever is missing (also the retry after being offline).
func refill() -> void:
	if _on:
		_load("rewarded")
		_load("interstitial")

# --- AdMob ----------------------------------------------------------------------

func _start() -> void:
	# tells Google's consent tool that these players are under age: no consent form, no personalised ads
	var p := ConsentRequestParameters.new()
	p.tag_for_under_age_of_consent = true
	UserMessagingPlatform.consent_information.update(p, _init_sdk, func(_e: FormError) -> void: _init_sdk())

func _init_sdk() -> void:
	if _callbacks.has("init"):
		return
	var rc := RequestConfiguration.new()
	rc.tag_for_child_directed_treatment = RequestConfiguration.TagForChildDirectedTreatment.TRUE
	rc.max_ad_content_rating = RequestConfiguration.MAX_AD_CONTENT_RATING_G
	MobileAds.set_request_configuration(rc)
	var done := OnInitializationCompleteListener.new()
	done.on_initialization_complete = func(_s: InitializationStatus) -> void:
		_on = true
		refill()
	_callbacks.init = done
	MobileAds.initialize(done)

func _load(kind: String) -> void:
	if _loading[kind] or _ad[kind] != null:
		return
	_loading[kind] = true
	var cb = RewardedAdLoadCallback.new() if kind == "rewarded" else InterstitialAdLoadCallback.new()
	cb.on_ad_loaded = func(ad) -> void:
		_loading[kind] = false
		_ad[kind] = ad
		ad.full_screen_content_callback = _screen_callback(kind)
		print("ads: %s ready" % kind)
	cb.on_ad_failed_to_load = func(e: LoadAdError) -> void:
		_loading[kind] = false
		print("ads: %s not loaded: %s" % [kind, e.message])
	_callbacks[kind] = cb
	if kind == "rewarded":
		RewardedAdLoader.new().load(_unit(kind), AdRequest.new(), cb)
	else:
		InterstitialAdLoader.new().load(_unit(kind), AdRequest.new(), cb)

func _screen_callback(kind: String) -> FullScreenContentCallback:
	var cb := FullScreenContentCallback.new()
	cb.on_ad_dismissed_full_screen_content = func() -> void: _ended(kind)
	cb.on_ad_failed_to_show_full_screen_content = func(_e: AdError) -> void: _ended(kind)
	_callbacks[kind + "_screen"] = cb
	return cb

func _ended(kind: String) -> void:
	if _showing != kind:
		return
	if _ad[kind]:
		_ad[kind].destroy()
	_ad[kind] = null
	_showing = ""
	_closed.emit()
	_load(kind)

func _notification(what: int) -> void:
	# back in the game but the ad never reported that it closed: don't leave the player stuck
	if what == NOTIFICATION_APPLICATION_RESUMED and _showing != "":
		var kind := _showing
		await get_tree().create_timer(3.0).timeout
		_ended(kind)
