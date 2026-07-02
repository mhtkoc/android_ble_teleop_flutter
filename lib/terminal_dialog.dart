import 'package:flutter/material.dart';

/// Shows the BLE terminal dialog. The caller provides the macros list,
/// a sender function, and a callback to open the macro editor.
Future<void> showTerminalDialog({
  required BuildContext context,
  required List<Map<String, String>> macros,
  required Future<void> Function(String, StateSetter, List<String>)
  sendTerminalCommand,
  required VoidCallback openMacroEditor,
}) {
  final TextEditingController terminalController = TextEditingController();
  final List<String> terminalHistory = [];

  return showDialog(
    context: context,
    builder: (BuildContext context) {
      return StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 12.0,
              vertical: 12.0,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12.0,
              vertical: 12.0,
            ),
            title: const Row(
              children: [
                Icon(Icons.terminal),
                SizedBox(width: 8),
                Text('BLE Terminal'),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: MediaQuery.of(context).size.height * 0.65,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Hızlı Komutlar:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.of(context).pop();
                            openMacroEditor();
                          },
                          icon: const Icon(Icons.edit, size: 16),
                          label: const Text('Düzenle'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: macros.map((macro) {
                        final isStop = macro['command'] == 'S0';
                        return ElevatedButton(
                          onPressed: () => sendTerminalCommand(
                            macro['command'] ?? '',
                            setDialogState,
                            terminalHistory,
                          ),
                          style: isStop
                              ? ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                )
                              : null,
                          child: Text(
                            macro['name'] ?? '',
                            style: isStop
                                ? const TextStyle(color: Colors.white)
                                : null,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding: const EdgeInsets.all(8),
                      child: ListView.builder(
                        itemCount: terminalHistory.length,
                        itemBuilder: (context, index) {
                          return Text(
                            terminalHistory[index],
                            style: const TextStyle(
                              color: Colors.green,
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Text(
                          '> ',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Expanded(
                          child: TextField(
                            controller: terminalController,
                            decoration: const InputDecoration(
                              hintText:
                                  'Komut girin (örn: F10, B5, L3, R7, S0)',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onSubmitted: (value) {
                              if (value.isNotEmpty) {
                                sendTerminalCommand(
                                  value,
                                  setDialogState,
                                  terminalHistory,
                                );
                                terminalController.clear();
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: () {
                            if (terminalController.text.isNotEmpty) {
                              sendTerminalCommand(
                                terminalController.text,
                                setDialogState,
                                terminalHistory,
                              );
                              terminalController.clear();
                            }
                          },
                          child: const Text('Gönder'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                child: const Text('Temizle'),
                onPressed: () {
                  setDialogState(() {
                    terminalHistory.clear();
                  });
                },
              ),
              TextButton(
                child: const Text('Kapat'),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          );
        },
      );
    },
  );
}
