class ProfileState {
  const ProfileState({
    this.isUpdatingProfile = false,
    this.isUpdatingPassword = false,
    this.profileErrorMessage,
    this.profileFieldErrors = const {},
    this.passwordErrorMessage,
    this.passwordFieldErrors = const {},
  });

  final bool isUpdatingProfile;
  final bool isUpdatingPassword;
  final String? profileErrorMessage;
  final Map<String, List<String>> profileFieldErrors;
  final String? passwordErrorMessage;
  final Map<String, List<String>> passwordFieldErrors;

  String? firstProfileFieldError(String field) {
    final errors = profileFieldErrors[field];
    if (errors == null || errors.isEmpty) return null;
    return errors.first;
  }

  String? firstPasswordFieldError(String field) {
    final errors = passwordFieldErrors[field];
    if (errors == null || errors.isEmpty) return null;
    return errors.first;
  }

  ProfileState copyWith({
    bool? isUpdatingProfile,
    bool? isUpdatingPassword,
    String? profileErrorMessage,
    bool clearProfileError = false,
    Map<String, List<String>>? profileFieldErrors,
    String? passwordErrorMessage,
    bool clearPasswordError = false,
    Map<String, List<String>>? passwordFieldErrors,
  }) {
    return ProfileState(
      isUpdatingProfile: isUpdatingProfile ?? this.isUpdatingProfile,
      isUpdatingPassword: isUpdatingPassword ?? this.isUpdatingPassword,
      profileErrorMessage: clearProfileError
          ? null
          : (profileErrorMessage ?? this.profileErrorMessage),
      profileFieldErrors: clearProfileError
          ? const {}
          : (profileFieldErrors ?? this.profileFieldErrors),
      passwordErrorMessage: clearPasswordError
          ? null
          : (passwordErrorMessage ?? this.passwordErrorMessage),
      passwordFieldErrors: clearPasswordError
          ? const {}
          : (passwordFieldErrors ?? this.passwordFieldErrors),
    );
  }
}
