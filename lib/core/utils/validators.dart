// FR-FRND-02, UC-AUTH-01: validate input rỗng, định dạng email/SĐT/username
class Validators {
  Validators._();

  static const minimumPasswordLength = 6;

  static bool isNotEmpty(String? value) =>
      value != null && value.trim().isNotEmpty;

  static bool isEmail(String value) {
    // Only catches typing slips such as a missing @; the server has the last
    // word, so valid addresses like "name+tag@example.com" must pass.
    final regex = RegExp(r'^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$');
    return regex.hasMatch(value);
  }

  static bool isValidPassword(String? value) =>
      value != null && value.length >= minimumPasswordLength;
}
