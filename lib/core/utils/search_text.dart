/// Lower-cases and strips accents so "tieng nhat" finds "Tiếng Nhật" and
/// "francais" finds "Français".
String foldSearchText(String value) {
  const accented =
      'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđçñëïüöäåîû';
  const plain =
      'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyydcneiuoaaiu';
  var result = value.toLowerCase();
  for (var index = 0; index < accented.length; index++) {
    result = result.replaceAll(accented[index], plain[index]);
  }
  return result;
}
