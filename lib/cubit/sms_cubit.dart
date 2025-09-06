import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'sms_state.dart';

class SmsCubit extends Cubit<SmsState> {
  static const platform = MethodChannel('uz.moomkin.sms/sms_sender');

  SmsCubit() : super(const SmsState());

  FilePickerResult? result;

  Future<void> pickExcelFile() async {
    try {
      emit(state.copyWith(status: SmsStatus.loading));

      result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result != null && result?.files.single.path != null) {
        final filePath = result?.files.single.path!;
        final fileName = result?.files.single.name;

        emit(state.copyWith(
          status: SmsStatus.fileSelected,
          filePath: filePath,
          fileName: fileName,
        ));

        await readExcelFile(filePath!, fileName!);
      } else {
        emit(const SmsState());
      }
    } catch (e) {
      emit(state.copyWith(
        status: SmsStatus.error,
        errorMessage: 'Fayl tanlashda xatolik: $e',
      ));
    }
  }

  Future<void> readExcelFile(String filePath, String fileName) async {
    try {
      emit(state.copyWith(status: SmsStatus.loading));

      var bytes = File(filePath).readAsBytesSync();
      var excel = Excel.decodeBytes(bytes);

      List<String> allNumbers = [];

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table];
        if (sheet == null) continue;

        int? telColumnIndex;

        if (sheet.rows.isNotEmpty) {
          var headerRow = sheet.rows[0];
          for (int i = 0; i < headerRow.length; i++) {
            var cell = headerRow[i];
            if (cell != null &&
                cell.value != null &&
                cell.value.toString().toLowerCase() == 'tel') {
              telColumnIndex = i;
              break;
            }
          }
        }

        if (telColumnIndex != null) {
          for (int i = 1; i < sheet.rows.length; i++) {
            var row = sheet.rows[i];
            if (row.length > telColumnIndex) {
              var cell = row[telColumnIndex];
              if (cell != null && cell.value != null) {
                String phoneNumber = cell.value.toString().trim();
                if (phoneNumber.isNotEmpty) {
                  phoneNumber = phoneNumber.replaceAll(RegExp(r'[^0-9+]'), '');
                  if (phoneNumber.isNotEmpty) {
                    allNumbers.add(phoneNumber);
                  }
                }
              }
            }
          }
        }
      }

      final validatedNumbers = _validatePhoneNumbers(allNumbers);

      emit(state.copyWith(
        status: SmsStatus.phoneNumbersLoaded,
        filePath: filePath,
        fileName: fileName,
        phoneNumbers: allNumbers,
        validPhoneNumbers: validatedNumbers['valid']!,
        invalidPhoneNumbers: validatedNumbers['invalid']!,
      ));
    } catch (e) {
      emit(state.copyWith(
        status: SmsStatus.error,
        errorMessage: 'Excel faylni o\'qishda xatolik: $e',
      ));
    }
  }

  Map<String, List<String>> _validatePhoneNumbers(List<String> numbers) {
    List<String> validNumbers = [];
    List<String> invalidNumbers = [];

    for (String number in numbers) {
      String processedNumber = _processPhoneNumber(number);
      if (_isValidPhoneNumber(processedNumber)) {
        validNumbers.add(processedNumber);
      } else {
        invalidNumbers.add(number);
      }
    }

    return {
      'valid': validNumbers,
      'invalid': invalidNumbers,
    };
  }

  String _processPhoneNumber(String number) {
    number = number.replaceAll(RegExp(r'[^0-9+]'), '');

    if (number.startsWith('998') && !number.startsWith('+')) {
      number = '+$number';
    }

    if (!number.startsWith('+998') && number.length == 9) {
      number = '+998$number';
    }

    if (number.startsWith('8') && number.length == 12) {
      number = '+998${number.substring(1)}';
    }

    return number;
  }

  bool _isValidPhoneNumber(String number) {
    if (!number.startsWith('+998')) return false;

    if (number.length != 13) return false;

    final validPrefixes = ['90', '91', '93', '94', '95', '97', '98', '99', '33', '88', '77'];
    final prefix = number.substring(4, 6);

    return validPrefixes.contains(prefix);
  }

  Future<void> sendSmsToAll(String message) async {
    Set<Map<String, dynamic>> phoneSendStatus = {};
    if (state.status != SmsStatus.phoneNumbersLoaded) return;

    final numbers = state.validPhoneNumbers;
    if (numbers.isEmpty || message.isEmpty) return;

    int sentCount = 0;
    int failedCount = 0;

    for (int i = 0; i < numbers.length; i++) {
      String phoneNumber = numbers[i];

      emit(state.copyWith(
        status: SmsStatus.sending,
        phoneNumbers: numbers,
        sentCount: sentCount,
        failedCount: failedCount,
        currentNumber: phoneNumber,
      ));

      try {
        final bool result = await platform.invokeMethod('sendSMS', {
          'phone': phoneNumber,
          'message': message,
        });

        if (result) {
          sentCount++;
        } else {
          failedCount++;
        }

        await Future.delayed(const Duration(milliseconds: 500));
        phoneSendStatus.add({
          'phone': phoneNumber,
          'message': message,
          'date': DateTime.now().toIso8601String(),
          'status': result ? 'sent' : 'failed',
        });
      } catch (e) {
        failedCount++;
        phoneSendStatus.add({
          'phone': phoneNumber,
          'message': message,
          'date': DateTime.now().toIso8601String(),
          'status': 'error',
        });
      }
    }

    emit(state.copyWith(
      status: SmsStatus.sendingComplete,
      sentCount: sentCount,
      failedCount: failedCount,
      phoneNumbers: numbers,
      currentNumber: null,
      phoneSendStatus: phoneSendStatus,
    ));
  }

  void reset() {
    emit(const SmsState());
  }

  void resetToPhoneNumbers() {
    if (state.status == SmsStatus.sendingComplete) {
      emit(state.copyWith(
        status: SmsStatus.phoneNumbersLoaded,
        filePath: '',
        fileName: '',
        validPhoneNumbers: state.phoneNumbers,
        invalidPhoneNumbers: const [],
        sentCount: 0,
        failedCount: 0,
        currentNumber: null,
      ));
    }
  }

  Future<void> exportSendStatusToExcel() async {
    try {
      if (state.phoneSendStatus.isEmpty) {
        emit(state.copyWith(
          status: SmsStatus.error,
          errorMessage: 'Ma\'lumot mavjud emas',
        ));
        return;
      }

      var excel = Excel.createExcel();
      Sheet sheetObject = excel['SMS Status'];

      CellStyle headerStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.blue50,
      );

      var headers = ['Telefon raqam', 'Xabar', 'Sana', 'Holat'];
      for (int i = 0; i < headers.length; i++) {
        var cell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      int rowIndex = 1;
      for (var statusData in state.phoneSendStatus) {
        var phoneCell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex));
        phoneCell.value = TextCellValue(statusData['phone'] ?? '');

        var messageCell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex));
        messageCell.value = TextCellValue(statusData['message'] ?? '');

        var dateCell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex));
        String dateStr = statusData['date'] ?? '';
        if (dateStr.isNotEmpty) {
          try {
            DateTime date = DateTime.parse(dateStr);
            dateStr = '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
          } catch (e) {
            dateStr = statusData['date'] ?? '';
          }
        }
        dateCell.value = TextCellValue(dateStr);

        var statusCell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex));
        String statusText = '';
        String status = statusData['status'] ?? '';
        switch (status) {
          case 'sent':
            statusText = 'Yuborildi';
            break;
          case 'failed':
            statusText = 'Yuborilmadi';
            break;
          case 'error':
            statusText = 'Xatolik';
            break;
          default:
            statusText = status;
        }
        statusCell.value = TextCellValue(statusText);

        CellStyle statusStyle = CellStyle();
        if (status == 'sent') {
          statusStyle = CellStyle(backgroundColorHex: ExcelColor.green50);
        } else if (status == 'failed' || status == 'error') {
          statusStyle = CellStyle(backgroundColorHex: ExcelColor.red50);
        }
        statusCell.cellStyle = statusStyle;

        rowIndex++;
      }

      sheetObject.setColumnWidth(0, 20);
      sheetObject.setColumnWidth(1, 40);
      sheetObject.setColumnWidth(2, 25);
      sheetObject.setColumnWidth(3, 15);

      List<int>? fileBytes = excel.save();
      if (fileBytes == null) {
        emit(state.copyWith(
          status: SmsStatus.error,
          errorMessage: 'Excel faylni yaratishda xatolik',
        ));
        return;
      }

      final String fileName = 'SMS_Status_${DateTime.now().millisecondsSinceEpoch}.xlsx';

      try {
        // Avval path_provider bilan urinib ko'rish
        final Directory tempDir = await getTemporaryDirectory();
        final String filePath = '${tempDir.path}/$fileName';

        File file = File(filePath);
        await file.writeAsBytes(fileBytes);

        await Share.shareXFiles(
          [XFile(filePath)],
          text: 'SMS yuborish hisoboti',
          subject: fileName,
        );
      } catch (pathError) {
        // Agar path_provider ishlamasa, bytes orqali share qilish
        final tempFile = XFile.fromData(
          Uint8List.fromList(fileBytes),
          name: fileName,
          mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        );

        await Share.shareXFiles(
          [tempFile],
          text: 'SMS yuborish hisoboti',
          subject: fileName,
        );
      }

      emit(state.copyWith(
        status: SmsStatus.sendingComplete,
        errorMessage: null,
      ));
    } catch (e, s) {
      print('$s$e');
      emit(state.copyWith(
        status: SmsStatus.error,
        errorMessage: 'Excel faylni saqlashda xatolik: $e',
      ));
    }
  }

  Future<void> downloadSendStatusExcel() async {
    try {
      if (state.phoneSendStatus.isEmpty) {
        emit(state.copyWith(
          status: SmsStatus.error,
          errorMessage: 'Ma\'lumot mavjud emas',
        ));
        return;
      }

      var excel = Excel.createExcel();
      Sheet sheetObject = excel['SMS Status'];

      CellStyle headerStyle = CellStyle(
        bold: true,
        backgroundColorHex: ExcelColor.blue50,
      );

      var headers = ['Tel', 'Xabar', 'Sana', 'Holat'];
      for (int i = 0; i < headers.length; i++) {
        var cell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      int rowIndex = 1;
      for (var statusData in state.phoneSendStatus) {
        var phoneCell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex));
        phoneCell.value = TextCellValue(statusData['phone'] ?? '');

        var messageCell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex));
        messageCell.value = TextCellValue(statusData['message'] ?? '');

        var dateCell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex));
        String dateStr = statusData['date'] ?? '';
        if (dateStr.isNotEmpty) {
          try {
            DateTime date = DateTime.parse(dateStr);
            dateStr = '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
          } catch (e) {
            dateStr = statusData['date'] ?? '';
          }
        }
        dateCell.value = TextCellValue(dateStr);

        var statusCell = sheetObject.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex));
        String statusText = '';
        String status = statusData['status'] ?? '';
        switch (status) {
          case 'sent':
            statusText = 'Yuborildi';
            break;
          case 'failed':
            statusText = 'Yuborilmadi';
            break;
          case 'error':
            statusText = 'Xatolik';
            break;
          default:
            statusText = status;
        }
        statusCell.value = TextCellValue(statusText);

        CellStyle statusStyle = CellStyle();
        if (status == 'sent') {
          statusStyle = CellStyle(backgroundColorHex: ExcelColor.green50);
        } else if (status == 'failed' || status == 'error') {
          statusStyle = CellStyle(backgroundColorHex: ExcelColor.red50);
        }
        statusCell.cellStyle = statusStyle;

        rowIndex++;
      }

      sheetObject.setColumnWidth(0, 20);
      sheetObject.setColumnWidth(1, 40);
      sheetObject.setColumnWidth(2, 25);
      sheetObject.setColumnWidth(3, 15);

      List<int>? fileBytes = excel.save();
      if (fileBytes == null) {
        emit(state.copyWith(
          status: SmsStatus.error,
          errorMessage: 'Excel faylni yaratishda xatolik',
        ));
        return;
      }

      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'SMS hisobotini saqlash',
        fileName: 'SMS Status .xlsx',
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        bytes: Uint8List.fromList(fileBytes), // To'g'ri bytes
      );

      if (outputFile != null) {
        emit(state.copyWith(
          status: SmsStatus.sendingComplete,
          errorMessage: null,
        ));
      }
    } catch (e, s) {
      print('$s$e');
      emit(state.copyWith(
        status: SmsStatus.error,
        errorMessage: 'Excel faylni saqlashda xatolik: $e',
      ));
    }
  }
}