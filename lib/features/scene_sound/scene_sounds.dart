/// One looping recording: `assets/sounds/<name>.mp3`.
///
/// [period] is the length of the loop in seconds. It must be the exact number:
/// the length a browser reports for an MP3 also counts silence that was only
/// added by the encoder. It is null while nobody has measured it.
typedef SceneClip = ({String name, double? period});

/// The two kinds of scenery with a sound, and what the person may choose.
enum SceneSoundChoice { off, background, map }

/// Playback gain for every scene once the fade-in has finished.
const sceneSoundVolume = .25;

/// Extra sound before and after the loop in every file, in seconds: the end of
/// the loop comes before it and its beginning after it.
const sceneClipPadding = .25;

/// Every scenery of the shop and its clip.
const sceneSounds = <String, String>{
  'bg_meadow': 'meadow',
  'bg_picnic': 'meadow',
  'map_picnic': 'meadow',
  'bg_tulip': 'meadow',
  'map_tulip': 'meadow',
  'bg_lavender': 'meadow',
  'map_forest': 'forest',
  'bg_mushroom': 'night_forest',
  'map_mushroom': 'night_forest',
  'bg_autumn': 'autumn',
  'map_dalat': 'autumn',
  'bg_beach': 'waves',
  'map_island': 'waves',
  'bg_ocean': 'underwater',
  'map_ocean': 'underwater',
  'bg_halong': 'bay',
  'map_halong': 'bay',
  'bg_pool': 'pool',
  'map_pool': 'pool',
  'bg_snow': 'snow',
  'map_snow': 'snow',
  'bg_aurora': 'snow',
  'bg_rice': 'rice',
  'map_vietnam': 'rice',
  'bg_cafe': 'cafe_rain',
  'bg_boba': 'shop',
  'map_boba': 'shop',
  'map_bakery': 'shop',
  'map_foodie': 'street_food',
  'bg_library': 'library',
  'bg_school': 'school',
  'map_school': 'school',
  'bg_train': 'train',
  'bg_onsen': 'onsen',
  'bg_galaxy': 'space',
  'bg_moon': 'space',
  'map_space': 'space',
  'map_moon': 'space',
  'bg_balloons': 'sky',
  'map_sky': 'sky',
  'bg_castle': 'sky',
  'map_desert': 'desert',
  'map_dino': 'jungle',
  'bg_rooftop': 'city',
  'bg_neon': 'city_rain',
  'map_neon': 'city_rain',
  'bg_tet': 'tet',
  'map_tet': 'tet',
  'bg_xmas': 'xmas',
  'map_xmas': 'xmas',
  'bg_halloween': 'halloween',
  'map_halloween': 'halloween',
  'bg_lantern': 'lantern',
  'map_lantern': 'lantern',
  'map_zodiac': 'zodiac',
  'bg_concert': 'concert',
  'map_concert': 'concert',
  'bg_champion': 'champion',
  'map_park': 'park',
  'bg_arcade': 'arcade',
  'map_arcade': 'arcade',
  'bg_vapor': 'vapor',
  'map_vapor': 'vapor',
  'bg_lofi': 'lofi',
  'map_lofi': 'lofi',
  'bg_candy': 'candy',
  'map_candy': 'candy',
  'bg_sakura': 'sakura',
  'map_sakura': 'sakura',
};

/// The exact loop length of each clip in seconds, from its credits.
const sceneClipPeriods = <String, double>{
  'arcade': 25.6,
  'autumn': 22,
  'bay': 22,
  'cafe_rain': 22,
  'candy': 24,
  'champion': 24,
  'city': 22,
  'city_rain': 22,
  'concert': 24,
  'desert': 22,
  'forest': 22,
  'halloween': 24,
  'jungle': 22,
  'lantern': 26.4,
  'library': 22,
  'lofi': 25.6,
  'meadow': 22,
  'night_forest': 22,
  'onsen': 22,
  'park': 24,
  'pool': 22,
  'rice': 22,
  'sakura': 26,
  'school': 22,
  'shop': 22,
  'sky': 22,
  'snow': 22,
  'space': 22,
  'street_food': 22,
  'tet': 30.58,
  'train': 22,
  'underwater': 22,
  'vapor': 24,
  'waves': 22,
  'xmas': 24,
  'zodiac': 24,
};

/// The clip of a scenery. Nothing equipped, or an id this version does not
/// know, sounds like the picture that is drawn for it: the meadow or the
/// forest.
SceneClip sceneClipFor(SceneSoundChoice kind, String? sceneryId) {
  final name = sceneSounds[sceneryId] ??
      (kind == SceneSoundChoice.map ? 'forest' : 'meadow');
  return (name: name, period: sceneClipPeriods[name]);
}
