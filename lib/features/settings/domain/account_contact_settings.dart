class AccountContactSettings {
  const AccountContactSettings({
    required this.email,
    required this.phone,
    required this.emailConfirmed,
    required this.phoneConfirmed,
    required this.showEmailToFriends,
    required this.showPhoneToFriends,
    this.friendVisibilityAvailable = true,
  });

  /// Empty for a Facebook account that shared none.
  final String email;
  final String? phone;
  final bool emailConfirmed;
  final bool phoneConfirmed;
  final bool showEmailToFriends;
  final bool showPhoneToFriends;

  /// False while the server has no contact-sharing contract yet; the account
  /// email can still be shown and changed.
  final bool friendVisibilityAvailable;

  bool get hasEmail => email.isNotEmpty;

  factory AccountContactSettings.fromJson(Map<String, dynamic> json) {
    return AccountContactSettings(
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      emailConfirmed: json['email_confirmed'] as bool? ?? false,
      phoneConfirmed: json['phone_confirmed'] as bool? ?? false,
      showEmailToFriends: json['show_email_to_friends'] as bool? ?? false,
      showPhoneToFriends: json['show_phone_to_friends'] as bool? ?? false,
    );
  }
}
