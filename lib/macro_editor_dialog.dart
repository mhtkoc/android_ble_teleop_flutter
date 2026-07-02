import 'package:flutter/material.dart';

Future<void> showMacroEditorDialog({
  required BuildContext context,
  required List<Map<String, String>> macros,
  required VoidCallback onSaved,
}) async {
  final ScrollController scrollController = ScrollController();
  // Per-item keys and focus nodes so we can scroll a focused item to center
  final List<GlobalKey> itemKeys = List.generate(
    macros.length,
    (_) => GlobalKey(),
  );
  final List<FocusNode> focusNodes = List.generate(
    macros.length,
    (_) => FocusNode(),
  );

  // Attach listeners to existing focus nodes
  for (var i = 0; i < focusNodes.length; i++) {
    final idx = i;
    focusNodes[idx].addListener(() {
      if (focusNodes[idx].hasFocus) {
        final ctx = itemKeys[idx].currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 300),
            alignment: 0.5,
            curve: Curves.easeOut,
          );
        }
      }
    });
  }

  await showDialog(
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
                Icon(Icons.edit),
                SizedBox(width: 8),
                Text('Makro Düzenleyici'),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: MediaQuery.of(context).size.height * 0.6,
              child: SingleChildScrollView(
                controller: scrollController,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: macros.length,
                      itemBuilder: (context, index) {
                        // Ensure keys/nodes lists match macros length
                        if (itemKeys.length < macros.length) {
                          itemKeys.addAll(
                            List.generate(
                              macros.length - itemKeys.length,
                              (_) => GlobalKey(),
                            ),
                          );
                        }
                        if (focusNodes.length < macros.length) {
                          final start = focusNodes.length;
                          for (var k = start; k < macros.length; k++) {
                            final fn = FocusNode();
                            final idx = k;
                            fn.addListener(() {
                              if (fn.hasFocus) {
                                final ctx = itemKeys[idx].currentContext;
                                if (ctx != null) {
                                  Scrollable.ensureVisible(
                                    ctx,
                                    duration: const Duration(milliseconds: 300),
                                    alignment: 0.5,
                                    curve: Curves.easeOut,
                                  );
                                }
                              }
                            });
                            focusNodes.add(fn);
                          }
                        }

                        final nameController = TextEditingController(
                          text: macros[index]['name'],
                        );
                        final commandController = TextEditingController(
                          text: macros[index]['command'],
                        );

                        return Card(
                          key: itemKeys[index],
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: TextField(
                                    focusNode: focusNodes[index],
                                    controller: nameController,
                                    decoration: const InputDecoration(
                                      labelText: 'Makro Adı',
                                      hintText: 'İleri Max, Geri Yavaş, vs.',
                                      isDense: true,
                                    ),
                                    onChanged: (v) => macros[index]['name'] = v,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 1,
                                  child: TextField(
                                    focusNode: focusNodes[index],
                                    controller: commandController,
                                    decoration: const InputDecoration(
                                      labelText: 'Komut',
                                      hintText: 'F10, B5, L3, R7, S0',
                                      isDense: true,
                                    ),
                                    onChanged: (v) =>
                                        macros[index]['command'] = v,
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => setDialogState(() {
                                    // dispose the focus node for removed item
                                    focusNodes[index].dispose();
                                    focusNodes.removeAt(index);
                                    itemKeys.removeAt(index);
                                    macros.removeAt(index);
                                  }),
                                  icon: const Icon(
                                    Icons.delete,
                                    color: Colors.red,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () {
                        setDialogState(() {
                          macros.add({'name': '', 'command': ''});
                          // add corresponding key and focus node
                          itemKeys.add(GlobalKey());
                          final fn = FocusNode();
                          final newIdx = focusNodes.length;
                          fn.addListener(() {
                            if (fn.hasFocus) {
                              final ctx = itemKeys[newIdx].currentContext;
                              if (ctx != null) {
                                Scrollable.ensureVisible(
                                  ctx,
                                  duration: const Duration(milliseconds: 300),
                                  alignment: 0.5,
                                  curve: Curves.easeOut,
                                );
                              }
                            }
                          });
                          focusNodes.add(fn);
                        });

                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          final newIndex = macros.length - 1;
                          final ctx = itemKeys[newIndex].currentContext;
                          if (ctx != null) {
                            Scrollable.ensureVisible(
                              ctx,
                              duration: const Duration(milliseconds: 300),
                              alignment: 0.5,
                              curve: Curves.easeOut,
                            );
                          }
                          // focus the name field for the new macro
                          if (focusNodes.length > newIndex) {
                            focusNodes[newIndex].requestFocus();
                          }
                        });
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Yeni Makro Ekle'),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Örnek Komutlar:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const Text(
                      'F10: İleri maksimum güç\nB5: Geri orta güç\nL3: Sol yavaş\nR7: Sağ hızlı\nS0: Dur',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => setDialogState(() {
                  macros.clear();
                  macros.addAll([
                    {'name': 'İleri Max', 'command': 'F10'},
                    {'name': 'Geri Orta', 'command': 'B5'},
                    {'name': 'Sol Yavaş', 'command': 'L3'},
                    {'name': 'Sağ Yavaş', 'command': 'R3'},
                    {'name': 'DUR', 'command': 'S0'},
                  ]);
                }),
                child: const Text('Varsayılan'),
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('İptal'),
              ),
              ElevatedButton(
                onPressed: () {
                  onSaved();
                  Navigator.of(context).pop();
                },
                child: const Text('Kaydet'),
              ),
            ],
          );
        },
      );
    },
  );
}
