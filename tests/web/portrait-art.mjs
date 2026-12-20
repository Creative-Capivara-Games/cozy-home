// Independent opaque landmarks in the V0.2 4x illustrations, in raster
// coordinates. The coral base is visible under the transparent sofa overlay.
// A match needs several parts of the same silhouette, not a single swatch.
export const portraitSprites = {
  sofa: { size: [272, 136], silhouette: [0, 0, 272, 136], samples: [
    [118, 17, 'ed806d'], [163, 37, 'ed806d'], [244, 67, 'ed806d'], [28, 76, 'ed806d'],
    [224, 19, 'ed806d'], [106, 48, 'ed806d'], [53, 23, 'ed806d'], [142, 86, 'ed806d'],
    [76, 87, 'ed806d'], [191, 87, 'ed806d'], [237, 40, 'ed806d'], [100, 28, 'ed806d'],
    [124, 37, 'ed806d'], [147, 50, 'ed806d'], [33, 125, 'a06241'], [233, 125, 'a06241'],
    [257, 83, 'ed806d'], [109, 87, 'ed806d'], [54, 58, 'ffcc61'], [213, 63, '23656e'],
  ] },
  plant: { size: [88, 128], silhouette: [0, 0, 88, 128], samples: [
    [45, 83, 'ffb47d'], [65, 38, '85ae66'], [21, 83, 'ffb47d'], [36, 16, '23656e'],
    [31, 37, '23656e'], [66, 84, 'ffb47d'], [43, 116, 'ed806d'], [33, 99, 'ed806d'],
    [13, 45, '85ae66'], [53, 100, 'ed806d'], [76, 55, '23656e'], [45, 29, '23656e'],
    [51, 51, '85ae66'], [33, 84, 'ffb47d'], [20, 60, '85ae66'], [35, 54, '23656e'],
    [58, 118, 'ed806d'], [29, 118, 'ed806d'], [30, 26, '23656e'], [56, 82, 'ffb47d'],
  ] },
  lamp: { size: [88, 216], silhouette: [0, 0, 88, 216], samples: [
    [39, 43, 'e6b866'], [37, 202, '23656e'], [40, 15, 'e6b866'], [69, 55, 'e6b866'],
    [63, 29, 'e6b866'], [63, 204, '23656e'], [47, 57, 'e6b866'], [43, 96, 'b87246'],
    [43, 135, 'b87246'], [14, 56, 'e6b866'], [31, 57, 'e6b866'], [44, 169, 'b87246'],
    [43, 29, 'e6b866'], [50, 201, '23656e'], [59, 13, 'e6b866'], [21, 205, '23656e'],
    [66, 42, 'e6b866'], [19, 31, 'e6b866'], [44, 116, 'b87246'], [33, 34, 'e6b866'],
  ] },
  shelf: { size: [184, 48], silhouette: [0, 0, 184, 48], samples: [
    // Solid areas between the painted highlights and inside both brackets.
    // The narrow strip below the plank blends with the outline at high DPR.
    [151, 9, 'fcc481'], [117, 9, 'fcc481'], [25, 29, 'b46a45'], [158, 31, 'b46a45'],
    [142, 9, 'fcc481'], [146, 9, 'fcc481'], [156, 9, 'fcc481'], [161, 9, 'fcc481'],
    [166, 9, 'fcc481'], [171, 9, 'fcc481'], [120, 9, 'fcc481'], [114, 9, 'fcc481'],
    [23, 31, 'b46a45'], [28, 29, 'b46a45'], [24, 33, 'b46a45'], [155, 29, 'b46a45'],
    [160, 29, 'b46a45'], [159, 33, 'b46a45'], [25, 31, 'b46a45'], [156, 31, 'b46a45'],
  ] },
  figure: { size: [64, 72], silhouette: [0, 0, 64, 72], samples: [
    [49, 16, '55aaa2'], [31, 23, '55aaa2'], [35, 40, '55aaa2'], [46, 58, '55aaa2'],
    [30, 61, '55aaa2'], [13, 57, '55aaa2'], [26, 50, '55aaa2'], [32, 12, '55aaa2'],
    [42, 48, '55aaa2'], [9, 39, 'ffcc61'], [32, 32, '55aaa2'], [41, 22, '55aaa2'],
    [19, 63, '55aaa2'], [45, 9, '55aaa2'], [18, 51, '55aaa2'], [13, 45, 'ffcc61'],
    [39, 64, '55aaa2'], [48, 22, '55aaa2'], [29, 17, '55aaa2'], [29, 55, '55aaa2'],
  ] },
  poster: { size: [116, 148], silhouette: [0, 0, 116, 148], samples: [
    [25, 25, 'fff5d9'], [78, 25, 'fff5d9'], [22, 125, 'fff5d9'], [93, 125, 'fff5d9'],
    [51, 57, '397884'], [93, 34, 'fff5d9'], [43, 36, 'fff5d9'], [43, 108, 'fff5d9'],
    [70, 108, 'fff5d9'], [70, 59, '397884'], [41, 20, 'fff5d9'], [86, 81, '27596a'],
    [65, 37, 'fff5d9'], [95, 110, 'fff5d9'], [20, 110, 'fff5d9'], [22, 51, 'ad3940'],
    [57, 130, 'fff5d9'], [95, 20, 'fff5d9'], [80, 127, 'fff5d9'], [35, 127, 'fff5d9'],
  ] },
};

export const portraitTextures = [
  'sofa', 'sofa_mask', 'plant', 'floor_lamp', 'fixed_shelf', 'vintage_figure',
  'framed_show_poster_r2', 'wall', 'wall_mask', 'floor', 'davi_poster',
  'nataliana_room', 'book', 'lantern', 'magnifier', 'paper', 'village',
].map(id => 'assets/art/v02/' + id + '.svg');
