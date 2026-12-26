/// Canonical Moodtime atmospheric stage identifiers and metadata.
///
/// Matches `js/stages.js` (BRUSAN · Arena & Silicio v1.2) with full ES/EN
/// localization for native Android and iOS surfaces.
library;

enum StageId {
  amanecer,
  despejado,
  parcial,
  cubierto,
  niebla,
  lluvia,
  tormenta,
  nieve,
  viento,
  noche,
}

enum StageInk { light, dark }

enum StageLayout { centered, split }

class StageDefinition {
  const StageDefinition({
    required this.id,
    required this.index,
    required this.hex,
    required this.colorValue,
    required this.themeColor,
    required this.themeColorValue,
    required this.contrast,
    required this.ink,
    required this.layout,
    required this.titleLine1Es,
    required this.titleLine2Es,
    required this.shortLabelEs,
    required this.ariaDescEs,
    required this.titleLine1En,
    required this.titleLine2En,
    required this.shortLabelEn,
    required this.ariaDescEn,
  });

  final StageId id;
  final String index;
  final String hex;
  final int colorValue;
  final String themeColor;
  final int themeColorValue;
  final String contrast;
  final StageInk ink;
  final StageLayout layout;

  final String titleLine1Es;
  final String titleLine2Es;
  final String shortLabelEs;
  final String ariaDescEs;

  final String titleLine1En;
  final String titleLine2En;
  final String shortLabelEn;
  final String ariaDescEn;

  String get codeName => id.name;
  bool get isDarkInk => ink == StageInk.dark;
  bool get isLightInk => ink == StageInk.light;
  bool get isSplitLayout => layout == StageLayout.split;

  String titleLine1(String lang) => _isEn(lang) ? titleLine1En : titleLine1Es;
  String titleLine2(String lang) => _isEn(lang) ? titleLine2En : titleLine2Es;
  String fullTitle(String lang) => '${titleLine1(lang)} ${titleLine2(lang)}';
  String shortLabel(String lang) => _isEn(lang) ? shortLabelEn : shortLabelEs;
  String ariaDesc(String lang) => _isEn(lang) ? ariaDescEn : ariaDescEs;

  static bool _isEn(String lang) => lang.toLowerCase().startsWith('en');
}

const List<StageId> kStagesOrder = [
  StageId.amanecer,
  StageId.despejado,
  StageId.parcial,
  StageId.cubierto,
  StageId.niebla,
  StageId.lluvia,
  StageId.tormenta,
  StageId.nieve,
  StageId.viento,
  StageId.noche,
];

const Map<StageId, StageDefinition> kStages = {
  StageId.amanecer: StageDefinition(
    id: StageId.amanecer,
    index: '01',
    hex: '#24201B',
    colorValue: 0xFF24201B,
    themeColor: '#161411',
    themeColorValue: 0xFF161411,
    contrast: '7.7:1',
    ink: StageInk.light,
    layout: StageLayout.centered,
    titleLine1Es: 'AMANECER',
    titleLine2Es: 'SERENO',
    shortLabelEs: 'Amanecer',
    ariaDescEs: 'Etapa 01: Amanecer sereno con sol naciente y bruma baja',
    titleLine1En: 'SERENE',
    titleLine2En: 'DAWN',
    shortLabelEn: 'Dawn',
    ariaDescEn: 'Stage 01: Serene dawn with rising sun and low mist',
  ),
  StageId.despejado: StageDefinition(
    id: StageId.despejado,
    index: '02',
    hex: '#D4A359',
    colorValue: 0xFFD4A359,
    themeColor: '#D4A359',
    themeColorValue: 0xFFD4A359,
    contrast: '14.9:1',
    ink: StageInk.dark,
    layout: StageLayout.centered,
    titleLine1Es: 'DÍA',
    titleLine2Es: 'DESPEJADO',
    shortLabelEs: 'Despejado',
    ariaDescEs: 'Etapa 02: Día despejado y soleado con alta luminosidad',
    titleLine1En: 'CLEAR',
    titleLine2En: 'DAY',
    shortLabelEn: 'Clear',
    ariaDescEn: 'Stage 02: Clear and sunny day with bright light',
  ),
  StageId.parcial: StageDefinition(
    id: StageId.parcial,
    index: '03',
    hex: '#2589BD',
    colorValue: 0xFF2589BD,
    themeColor: '#1B5C7F',
    themeColorValue: 0xFF1B5C7F,
    contrast: '7.7:1',
    ink: StageInk.light,
    layout: StageLayout.centered,
    titleLine1Es: 'NUBES',
    titleLine2Es: 'DISPERSAS',
    shortLabelEs: 'Parcial',
    ariaDescEs: 'Etapa 03: Nubes dispersas con intervalos de sol',
    titleLine1En: 'SCATTERED',
    titleLine2En: 'CLOUDS',
    shortLabelEn: 'Partly',
    ariaDescEn: 'Stage 03: Scattered clouds with sunny breaks',
  ),
  StageId.cubierto: StageDefinition(
    id: StageId.cubierto,
    index: '04',
    hex: '#1E1B17',
    colorValue: 0xFF1E1B17,
    themeColor: '#1A1918',
    themeColorValue: 0xFF1A1918,
    contrast: '14.9:1',
    ink: StageInk.light,
    layout: StageLayout.centered,
    titleLine1Es: 'CIELO',
    titleLine2Es: 'CUBIERTO',
    shortLabelEs: 'Cubierto',
    ariaDescEs: 'Etapa 04: Cielo cubierto de nubosidad cerrada',
    titleLine1En: 'OVERCAST',
    titleLine2En: 'SKY',
    shortLabelEn: 'Overcast',
    ariaDescEn: 'Stage 04: Overcast sky with closed cloud cover',
  ),
  StageId.niebla: StageDefinition(
    id: StageId.niebla,
    index: '05',
    hex: '#24201B',
    colorValue: 0xFF24201B,
    themeColor: '#24201B',
    themeColorValue: 0xFF24201B,
    contrast: '13.9:1',
    ink: StageInk.light,
    layout: StageLayout.centered,
    titleLine1Es: 'NIEBLA',
    titleLine2Es: 'DENSA',
    shortLabelEs: 'Niebla',
    ariaDescEs: 'Etapa 05: Niebla densa y visibilidad reducida',
    titleLine1En: 'DENSE',
    titleLine2En: 'FOG',
    shortLabelEn: 'Fog',
    ariaDescEn: 'Stage 05: Dense fog with reduced visibility',
  ),
  StageId.lluvia: StageDefinition(
    id: StageId.lluvia,
    index: '06',
    hex: '#2589BD',
    colorValue: 0xFF2589BD,
    themeColor: '#1B668E',
    themeColorValue: 0xFF1B668E,
    contrast: '4.9:1',
    ink: StageInk.light,
    layout: StageLayout.split,
    titleLine1Es: 'LLUVIA',
    titleLine2Es: 'CONSTANTE',
    shortLabelEs: 'Lluvia',
    ariaDescEs: 'Etapa 06: Lluvia constante con frente húmedo activo',
    titleLine1En: 'STEADY',
    titleLine2En: 'RAIN',
    shortLabelEn: 'Rain',
    ariaDescEn: 'Stage 06: Steady rain with an active wet front',
  ),
  StageId.tormenta: StageDefinition(
    id: StageId.tormenta,
    index: '07',
    hex: '#121110',
    colorValue: 0xFF121110,
    themeColor: '#0F2736',
    themeColorValue: 0xFF0F2736,
    contrast: '12.4:1',
    ink: StageInk.light,
    layout: StageLayout.split,
    titleLine1Es: 'TORMENTA',
    titleLine2Es: 'ELÉCTRICA',
    shortLabelEs: 'Tormenta',
    ariaDescEs: 'Etapa 07: Tormenta eléctrica con descargas y lluvia intensa',
    titleLine1En: 'THUNDER',
    titleLine2En: 'STORM',
    shortLabelEn: 'Storm',
    ariaDescEn: 'Stage 07: Thunderstorm with lightning and heavy rain',
  ),
  StageId.nieve: StageDefinition(
    id: StageId.nieve,
    index: '08',
    hex: '#F4F1EA',
    colorValue: 0xFFF4F1EA,
    themeColor: '#2F3A44',
    themeColorValue: 0xFF2F3A44,
    contrast: '10.2:1',
    ink: StageInk.light,
    layout: StageLayout.split,
    titleLine1Es: 'NEVADA',
    titleLine2Es: 'INTENSA',
    shortLabelEs: 'Nevada',
    ariaDescEs: 'Etapa 08: Nevada intensa con cristalización fría',
    titleLine1En: 'HEAVY',
    titleLine2En: 'SNOW',
    shortLabelEn: 'Snow',
    ariaDescEn: 'Stage 08: Heavy snowfall under cold air mass',
  ),
  StageId.viento: StageDefinition(
    id: StageId.viento,
    index: '09',
    hex: '#24201B',
    colorValue: 0xFF24201B,
    themeColor: '#173D52',
    themeColorValue: 0xFF173D52,
    contrast: '8.4:1',
    ink: StageInk.light,
    layout: StageLayout.split,
    titleLine1Es: 'VIENTO',
    titleLine2Es: 'FUERTE',
    shortLabelEs: 'Viento',
    ariaDescEs: 'Etapa 09: Viento fuerte con ráfagas sostenidas',
    titleLine1En: 'STRONG',
    titleLine2En: 'WIND',
    shortLabelEn: 'Wind',
    ariaDescEn: 'Stage 09: Strong wind with sustained gusts',
  ),
  StageId.noche: StageDefinition(
    id: StageId.noche,
    index: '10',
    hex: '#121110',
    colorValue: 0xFF121110,
    themeColor: '#121110',
    themeColorValue: 0xFF121110,
    contrast: '16.4:1',
    ink: StageInk.light,
    layout: StageLayout.centered,
    titleLine1Es: 'NOCHE',
    titleLine2Es: 'DESPEJADA',
    shortLabelEs: 'Noche',
    ariaDescEs: 'Etapa 10: Noche despejada bajo cielo estrellado',
    titleLine1En: 'CLEAR',
    titleLine2En: 'NIGHT',
    shortLabelEn: 'Night',
    ariaDescEn: 'Stage 10: Clear night under a starry sky',
  ),
};

StageDefinition stageDefinitionFor(StageId id) => kStages[id]!;

StageId? parseStageId(String? raw) {
  if (raw == null) return null;
  final normalized = raw.trim().toLowerCase();
  for (final id in kStagesOrder) {
    if (id.name == normalized) return id;
  }
  return null;
}
