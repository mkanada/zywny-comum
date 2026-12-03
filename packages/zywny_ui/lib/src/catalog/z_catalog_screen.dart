import 'package:flutter/material.dart';

import 'catalog_buttons_page.dart';
import 'catalog_feedback_page.dart';
import 'catalog_forms_page.dart';
import 'catalog_marks_page.dart';
import 'catalog_structure_page.dart';
import 'catalog_tokens_page.dart';
import 'catalog_type_page.dart';

/// Os grupos do catálogo, na ordem das abas.
const List<String> kZCatalogGroups = [
  'Tokens',
  'Texto',
  'Estrutura',
  'Marcas',
  'Retorno',
  'Botões',
  'Formulários',
];

/// O catálogo do design system (DS04): cada componente nos seus estados, com o
/// nome do widget ao lado. Abre por sete toques no "Sobre o Zywny" e por
/// Ctrl+Shift+D. Está no app de produção também.
class ZCatalogScreen extends StatelessWidget {
  /// O catálogo com as sete abas.
  const ZCatalogScreen({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: kZCatalogGroups.length,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Catálogo'),
        bottom: TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [for (final g in kZCatalogGroups) Tab(text: g)],
        ),
      ),
      body: TabBarView(
        children: [
          const CatalogTokensPage(),
          const CatalogTypePage(),
          const CatalogStructurePage(),
          const CatalogMarksPage(),
          const CatalogFeedbackPage(),
          const CatalogButtonsPage(),
          const CatalogFormsPage(),
        ],
      ),
    ),
  );
}

/// A rota do catálogo (o "Sobre" e o atalho a empurram).
Route<void> zCatalogRoute() => MaterialPageRoute<void>(
  settings: const RouteSettings(name: 'catalogo'),
  builder: (_) => const ZCatalogScreen(),
);
