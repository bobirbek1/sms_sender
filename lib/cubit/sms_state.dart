import 'package:equatable/equatable.dart';

enum SmsStatus {
  initial,
  loading,
  fileSelected,
  phoneNumbersLoaded,
  sending,
  sendingComplete,
  error,
}

class SmsState extends Equatable {
  final SmsStatus status;
  final String? filePath;
  final String? fileName;
  final List<String> phoneNumbers;
  final List<String> validPhoneNumbers;
  final List<String> invalidPhoneNumbers;
  final Set<Map<String, dynamic>> phoneSendStatus;
  final int sentCount;
  final int failedCount;
  final String? currentNumber;
  final String? errorMessage;

  const SmsState({
    this.status = SmsStatus.initial,
    this.filePath,
    this.fileName,
    this.phoneNumbers = const [],
    this.validPhoneNumbers = const [],
    this.invalidPhoneNumbers = const [],
    this.sentCount = 0,
    this.failedCount = 0,
    this.currentNumber,
    this.errorMessage,
    this.phoneSendStatus = const {},
  });

  int get totalCount => phoneNumbers.length;
  int get validCount => validPhoneNumbers.length;
  int get invalidCount => invalidPhoneNumbers.length;
  double get progress => totalCount > 0 ? (sentCount + failedCount) / totalCount : 0;

  SmsState copyWith({
    SmsStatus? status,
    String? filePath,
    String? fileName,
    List<String>? phoneNumbers,
    List<String>? validPhoneNumbers,
    List<String>? invalidPhoneNumbers,
    int? sentCount,
    int? failedCount,
    String? currentNumber,
    String? errorMessage,
    Set<Map<String, dynamic>>? phoneSendStatus,
  }) {
    return SmsState(
      status: status ?? this.status,
      filePath: filePath ?? this.filePath,
      fileName: fileName ?? this.fileName,
      phoneNumbers: phoneNumbers ?? this.phoneNumbers,
      validPhoneNumbers: validPhoneNumbers ?? this.validPhoneNumbers,
      invalidPhoneNumbers: invalidPhoneNumbers ?? this.invalidPhoneNumbers,
      sentCount: sentCount ?? this.sentCount,
      failedCount: failedCount ?? this.failedCount,
      currentNumber: currentNumber ?? this.currentNumber,
      errorMessage: errorMessage ?? this.errorMessage,
      phoneSendStatus: phoneSendStatus ?? this.phoneSendStatus,
    );
  }

  @override
  List<Object?> get props => [
        status,
        filePath,
        fileName,
        phoneNumbers,
        validPhoneNumbers,
        invalidPhoneNumbers,
        sentCount,
        failedCount,
        currentNumber,
        errorMessage,
      ];
}