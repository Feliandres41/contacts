import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/contacts_api.dart';

class ContactFormScreen extends StatefulWidget {
  const ContactFormScreen({super.key, this.contact});

  final Map<String, dynamic>? contact;

  @override
  State<ContactFormScreen> createState() => _ContactFormScreenState();
}

class _ContactFormScreenState extends State<ContactFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _number;
  late final TextEditingController _residence;
  late final TextEditingController _url;
  Map<String, String> _fieldErrors = {};

  bool get isEditing => widget.contact != null;

  @override
  void initState() {
    super.initState();
    final contact = widget.contact;
    _name = TextEditingController(text: contact?['name']?.toString() ?? '');
    _email = TextEditingController(text: contact?['email']?.toString() ?? '');
    _number = TextEditingController(text: contact?['number']?.toString() ?? '');
    _residence = TextEditingController(
      text: contact?['residence']?.toString() ?? '',
    );
    _url = TextEditingController(text: contact?['url']?.toString() ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _number.dispose();
    _residence.dispose();
    _url.dispose();
    super.dispose();
  }

  String? _urlValidator(String? value) {
    final url = value?.trim() ?? '';
    if (url.isEmpty) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'La URL no tiene un formato válido.';
    }
    return null;
  }

  // Valida el formulario y evita enviar cambios si no se modificó ningún campo.
  Future<void> _save() async {
    setState(() => _fieldErrors = {});
    if (!_formKey.currentState!.validate()) return;

    final fields = <String, dynamic>{
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'number': _number.text.trim(),
      'residence': _residence.text.trim().isEmpty
          ? null
          : _residence.text.trim(),
      'url': _url.text.trim().isEmpty ? null : _url.text.trim(),
    };

    if (isEditing) {
      final original = widget.contact!;
      final unchanged = fields.entries.every(
        (entry) =>
            (entry.value?.toString() ?? '') ==
            (original[entry.key]?.toString() ?? ''),
      );
      if (unchanged) {
        Navigator.pop(context);
        return;
      }
    }

    if (fields.isEmpty) {
      Navigator.pop(context);
      return;
    }

    final api = context.read<ContactsApi>();
    final result = isEditing
        ? await api.updateContact(widget.contact!['id'].toString(), fields)
        : await api.createContact(fields);
    if (!mounted) return;
    if (result.success) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message ?? 'Operación exitosa')),
      );
    } else {
      setState(() {
        _fieldErrors = result.errors.map(
          (key, value) => MapEntry(key, value.join(' ')),
        );
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message ?? 'No fue posible guardar')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<ContactsApi>().isLoading;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Editar contacto' : 'Nuevo contacto'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    TextFormField(
                      controller: _name,
                      maxLength: 255,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Nombre',
                        errorText: _fieldErrors['name'],
                        border: const OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'El nombre es obligatorio.';
                        }
                        if (value.trim().length > 255) {
                          return 'El nombre no puede superar los 255 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _email,
                      maxLength: 255,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Correo',
                        errorText: _fieldErrors['email'],
                        border: const OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final email = value?.trim() ?? '';
                        if (email.isEmpty) return 'El correo es obligatorio.';
                        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(email)) {
                          return 'El correo no tiene un formato válido.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _number,
                      maxLength: 20,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Número',
                        errorText: _fieldErrors['number'],
                        border: const OutlineInputBorder(),
                        counterText: '',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'El número es obligatorio.';
                        }
                        if (value.trim().length > 20) {
                          return 'El número no puede superar los 20 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _residence,
                      maxLength: 255,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: 'Residencia',
                        errorText: _fieldErrors['residence'],
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _url,
                      maxLength: 255,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: 'URL de la imagen',
                        hintText: 'https://ejemplo.com/foto.jpg',
                        errorText: _fieldErrors['url'],
                        border: const OutlineInputBorder(),
                      ),
                      validator: _urlValidator,
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: isLoading ? null : _save,
                        child: isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                isEditing
                                    ? 'Guardar cambios'
                                    : 'Crear contacto',
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
