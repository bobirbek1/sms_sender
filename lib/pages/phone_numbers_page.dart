import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../cubit/sms_cubit.dart';
import '../cubit/sms_state.dart';

class PhoneNumbersPage extends StatelessWidget {
  const PhoneNumbersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: const Text('Telefon Raqamlari'),
      ),
      body: BlocBuilder<SmsCubit, SmsState>(
        builder: (context, state) {
          switch (state.status) {
            case SmsStatus.phoneNumbersLoaded:
              return Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16.0),
                    color: Theme.of(context).colorScheme.inversePrimary.withOpacity(0.1),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            _StatCard(
                              title: 'Jami',
                              count: state.totalCount,
                              color: Colors.blue,
                              icon: Icons.phone_android,
                            ),
                            _StatCard(
                              title: 'To\'g\'ri',
                              count: state.validCount,
                              color: Colors.green,
                              icon: Icons.check_circle,
                            ),
                            _StatCard(
                              title: 'Xato',
                              count: state.invalidCount,
                              color: Colors.red,
                              icon: Icons.error,
                            ),
                          ],
                        ),
                        if (state.fileName?.isNotEmpty == true) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.file_present, size: 16, color: Colors.grey.shade600),
                                const SizedBox(width: 6),
                                Text(
                                  state.fileName!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: DefaultTabController(
                      length: state.invalidCount > 0 ? 2 : 1,
                      child: Column(
                        children: [
                          if (state.invalidCount > 0)
                            TabBar(
                              labelColor: Theme.of(context).primaryColor,
                              tabs: [
                                Tab(
                                  text: 'To\'g\'ri raqamlar (${state.validCount})',
                                ),
                                Tab(
                                  text: 'Xato raqamlar (${state.invalidCount})',
                                ),
                              ],
                            ),
                          Expanded(
                            child: state.invalidCount > 0
                                ? TabBarView(
                                    children: [
                                      _PhoneNumbersList(
                                        phoneNumbers: state.validPhoneNumbers,
                                        isValid: true,
                                      ),
                                      _PhoneNumbersList(
                                        phoneNumbers: state.invalidPhoneNumbers,
                                        isValid: false,
                                      ),
                                    ],
                                  )
                                : _PhoneNumbersList(
                                    phoneNumbers: state.validPhoneNumbers,
                                    isValid: true,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            case SmsStatus.sendingComplete:
              return Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16.0),
                    color: Theme.of(context).colorScheme.inversePrimary.withOpacity(0.1),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _StatCard(
                          title: 'Jami',
                          count: state.totalCount,
                          color: Colors.blue,
                          icon: Icons.phone_android,
                        ),
                        _StatCard(
                          title: 'Yuborildi',
                          count: state.sentCount,
                          color: Colors.green,
                          icon: Icons.check_circle,
                        ),
                        _StatCard(
                          title: 'Xato',
                          count: state.failedCount,
                          color: Colors.red,
                          icon: Icons.error,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _PhoneNumbersList(
                      phoneNumbers: state.phoneNumbers,
                      isValid: true,
                    ),
                  ),
                ],
              );
            case SmsStatus.error:
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error,
                      size: 80,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Xatolik yuz berdi',
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.red,
                      ),
                    ),
                    if (state.errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        state.errorMessage!,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              );
            case SmsStatus.loading:
              return const Center(
                child: CircularProgressIndicator(),
              );
            default:
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.phone_disabled,
                      size: 80,
                      color: Colors.grey,
                    ),
                    SizedBox(height: 16),
                    Text(
                      'Telefon raqamlari mavjud emas',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.grey,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Avval Excel fayl tanlang',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                ),
              );
          }
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String title;
  final int count;
  final Color color;
  final IconData icon;

  const _StatCard({
    required this.title,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Container(
        width: 100,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 4),
            Text(
              count.toString(),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhoneNumbersList extends StatelessWidget {
  final List<String> phoneNumbers;
  final bool isValid;

  const _PhoneNumbersList({
    required this.phoneNumbers,
    required this.isValid,
  });

  @override
  Widget build(BuildContext context) {
    if (phoneNumbers.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isValid ? Icons.check_circle_outline : Icons.error_outline,
              size: 60,
              color: Colors.grey,
            ),
            const SizedBox(height: 8),
            Text(
              isValid ? 'To\'g\'ri raqamlar yo\'q' : 'Xato raqamlar yo\'q',
              style: const TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: phoneNumbers.length,
      itemBuilder: (context, index) {
        final phoneNumber = phoneNumbers[index];
        return Card(
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
          child: ListTile(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isValid ? Colors.green.shade50 : Colors.red.shade50,
                shape: BoxShape.circle,
                border: Border.all(
                  color: isValid ? Colors.green : Colors.red,
                  width: 2,
                ),
              ),
              child: Center(
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: isValid ? Colors.green : Colors.red,
                  ),
                ),
              ),
            ),
            title: Text(
              phoneNumber,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            subtitle: Text(
              isValid ? 'To\'g\'ri format' : 'Noto\'g\'ri format',
              style: TextStyle(
                fontSize: 12,
                color: isValid ? Colors.green : Colors.red,
              ),
            ),
            trailing: Icon(
              isValid ? Icons.check_circle : Icons.error,
              color: isValid ? Colors.green : Colors.red,
            ),
          ),
        );
      },
    );
  }
}