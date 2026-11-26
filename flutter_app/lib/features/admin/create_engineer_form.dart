import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_error.dart';
import '../../core/providers.dart';
import '../../data/models/user.dart';
import '../../shared/widgets/ui.dart';

class CreateEngineerForm extends ConsumerStatefulWidget {
  const CreateEngineerForm({super.key, required this.onCreated, required this.onCancel});

  final ValueChanged<User> onCreated;
  final VoidCallback onCancel;

  @override
  ConsumerState<CreateEngineerForm> createState() => _CreateEngineerFormState();
}

class _CreateEngineerFormState extends ConsumerState<CreateEngineerForm> {
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  bool _submitting = false;
  String? _error;
  Map<String, String> _fields = const {};

  @override
  void dispose() {
    for (final c in [_name, _mobile, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _submitting = true;
      _error = null;
      _fields = const {};
    });
    try {
      final engineer = await ref.read(adminApiProvider).createEngineer(fullName: _name.text, mobileNumber: _mobile.text, temporaryPassword: _password.text);
      _name.clear();
      _mobile.clear();
      _password.clear();
      widget.onCreated(engineer);
    } catch (error) {
      if (mounted) {
        setState(() {
          if (error is ApiError) {
            _fields = {
              for (final e in error.fieldErrors.entries)
                if (e.value.isNotEmpty) e.key: e.value.first,
            };
          }
          _error = errorMessage(error);
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final fields = [
      AppTextField(label: 'Full name', controller: _name, error: _fields['fullName']),
      AppTextField(
        label: 'Mobile number',
        controller: _mobile,
        keyboardType: TextInputType.phone,
        placeholder: '+1 202 555 0143',
        error: _fields['mobileNumber'],
      ),
      AppTextField(
        label: 'Temporary password',
        controller: _password,
        obscure: true,
        autofillHints: const [AutofillHints.newPassword],
        hint: 'Give it to the engineer privately. They must change it at first login.',
        error: _fields['temporaryPassword'],
      ),
    ];
    return Gap(
      gap: 16,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_error != null) AppAlert(_error!),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth >= 720) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < fields.length; i++) ...[if (i > 0) const SizedBox(width: 16), Expanded(child: fields[i])],
                ],
              );
            }
            return Gap(gap: 16, children: fields);
          },
        ),
        Wrap(
          spacing: 12,
          children: [
            AppButton(label: 'Create engineer', loading: _submitting, onPressed: _submit),
            AppButton(label: 'Cancel', variant: ButtonVariant.ghost, onPressed: widget.onCancel),
          ],
        ),
      ],
    );
  }
}
