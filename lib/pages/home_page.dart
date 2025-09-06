import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:permission_handler/permission_handler.dart';
import '../cubit/sms_cubit.dart';
import '../cubit/sms_state.dart';
import 'phone_numbers_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await Permission.sms.request();
    await Permission.storage.request();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('SMS Yuboruvchi'),
        actions: [
          BlocBuilder<SmsCubit, SmsState>(
            builder: (context, state) {
              if (state.status == SmsStatus.phoneNumbersLoaded || 
                  state.status == SmsStatus.sendingComplete) {
                return IconButton(
                  icon: const Icon(Icons.list),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PhoneNumbersPage(),
                      ),
                    );
                  },
                );
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      ),
      body: BlocConsumer<SmsCubit, SmsState>(
        listener: (context, state) {
          if (state.status == SmsStatus.error) {
            print('error: ${state.errorMessage}');

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage ?? 'Noma\'lum xatolik'),
                backgroundColor: Colors.red,
              ),
            );
          } else if (state.status == SmsStatus.sendingComplete) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Yakunlandi! Yuborildi: ${state.sentCount}, Xato: ${state.failedCount}',
                ),
                backgroundColor: state.failedCount > 0 ? Colors.orange : Colors.green,
              ),
            );
          }
        },
        builder: (context, state) {
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildExcelFileSection(context, state),
                  const SizedBox(height: 16),
                  _buildMessageSection(context, state),
                  const SizedBox(height: 16),
                  _buildSendButton(context, state),
                  const SizedBox(height: 16),
                  _buildStatusSection(context, state),
                  if (state.status == SmsStatus.phoneNumbersLoaded) ...[
                    const SizedBox(height: 16),
                    _buildPhoneNumbersPreview(context, state),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildExcelFileSection(BuildContext context, SmsState state) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Excel Fayl',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: state.status == SmsStatus.sending
                  ? null
                  : () => context.read<SmsCubit>().pickExcelFile(),
              icon: const Icon(Icons.file_upload),
              label: const Text('Excel fayl tanlash'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 45),
              ),
            ),
            if (state.status == SmsStatus.phoneNumbersLoaded || 
                state.status == SmsStatus.sendingComplete) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (state.status == SmsStatus.phoneNumbersLoaded && 
                        (state.fileName?.isNotEmpty ?? false))
                      Text(
                        'Fayl: ${state.fileName!}',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.blue.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatItem(
                          'Jami',
                          state.status == SmsStatus.phoneNumbersLoaded
                              ? state.totalCount
                              : state.totalCount,
                          Colors.blue,
                        ),
                        _buildStatItem(
                          'To\'g\'ri',
                          state.status == SmsStatus.phoneNumbersLoaded
                              ? state.validCount
                              : state.sentCount,
                          Colors.green,
                        ),
                        _buildStatItem(
                          'Xato',
                          state.status == SmsStatus.phoneNumbersLoaded
                              ? state.invalidCount
                              : state.failedCount,
                          Colors.red,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, int count, Color color) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildMessageSection(BuildContext context, SmsState state) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SMS Matni',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _messageController,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'SMS matnini kiriting...',
                border: OutlineInputBorder(),
              ),
              enabled: state.status != SmsStatus.sending,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSendButton(BuildContext context, SmsState state) {
    bool canSend = state.status == SmsStatus.phoneNumbersLoaded && state.validCount > 0;
    bool isSending = state.status == SmsStatus.sending;

    return ElevatedButton(
      onPressed: canSend && !isSending
          ? () {
              if (_messageController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('SMS matnini kiriting'),
                    backgroundColor: Colors.orange,
                  ),
                );
                return;
              }
              context.read<SmsCubit>().sendSmsToAll(_messageController.text);
            }
          : null,
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(double.infinity, 50),
        backgroundColor: Colors.deepPurple,
      ),
      child: isSending
          ? const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
                SizedBox(width: 10),
                Text('Yuborilmoqda...', style: TextStyle(color: Colors.white)),
              ],
            )
          : const Text(
              'Hammaga SMS Yuborish',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
    );
  }

  Widget _buildStatusSection(BuildContext context, SmsState state) {
    if (state.status == SmsStatus.sending) {
      return Card(
        color: Colors.blue.shade50,
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.send, color: Colors.blue),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Yuborilmoqda: ${state.currentNumber ?? ''}',
                      style: TextStyle(color: Colors.blue.shade700),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: state.progress,
                backgroundColor: Colors.blue.shade100,
                valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade600),
              ),
              const SizedBox(height: 8),
              Text(
                'Yuborildi: ${state.sentCount} / ${state.totalCount}',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.blue.shade700,
                ),
              ),
            ],
          ),
        ),
      );
    } else if (state.status == SmsStatus.sendingComplete) {
      return Column(
        children: [
          Card(
            color: state.failedCount > 0 ? Colors.orange.shade50 : Colors.green.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                children: [
                  Icon(
                    Icons.check_circle,
                    color: state.failedCount > 0 ? Colors.orange : Colors.green,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Yakunlandi!',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: state.failedCount > 0
                                ? Colors.orange.shade700
                                : Colors.green.shade700,
                          ),
                        ),
                        Text(
                          'Yuborildi: ${state.sentCount}, Xato: ${state.failedCount}',
                          style: TextStyle(
                            fontSize: 12,
                            color: state.failedCount > 0
                                ? Colors.orange.shade700
                                : Colors.green.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => context.read<SmsCubit>().reset(),
                    child: const Text('Yangi yuborish'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Hisobotni saqlash',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const SizedBox(width: 12),
                      ElevatedButton.icon(
                        onPressed: () => context.read<SmsCubit>().downloadSendStatusExcel(),
                        icon: const Icon(Icons.download),
                        label: const Text('Yuklash'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildPhoneNumbersPreview(BuildContext context, SmsState state) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [

                TextButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const PhoneNumbersPage(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.visibility, size: 18),
                  label:  Text('${state.validCount} to\'g\'ri raqamni ko\'rish'),
                ),
              ],
            ),
          ),

        ],
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }
}