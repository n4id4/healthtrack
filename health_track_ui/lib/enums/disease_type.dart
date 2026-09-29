enum DiseaseType {
  other,
  cardiovascular,
  respiratory,
  neurological,
  endocrine,
  gastrointestinal,
  musculoskeletal,
}

DiseaseType diseaseTypeFromJson(dynamic raw) {
  if (raw is int) {
    switch (raw) {
      case 1:
        return DiseaseType.cardiovascular;
      case 2:
        return DiseaseType.respiratory;
      case 3:
        return DiseaseType.neurological;
      case 4:
        return DiseaseType.endocrine;
      case 5:
        return DiseaseType.gastrointestinal;
      case 6:
        return DiseaseType.musculoskeletal;
      default:
        return DiseaseType.other;
    }
  }

  final value = raw?.toString().toLowerCase() ?? '';
  switch (value) {
    case 'cardiovascular':
    case 'kardiovaskularna':
      return DiseaseType.cardiovascular;
    case 'respiratory':
    case 'respiratorna':
      return DiseaseType.respiratory;
    case 'neurological':
    case 'neurolo\u0161ka':
      return DiseaseType.neurological;
    case 'endocrine':
    case 'endokrina':
      return DiseaseType.endocrine;
    case 'gastrointestinal':
    case 'gastrointestinalna':
      return DiseaseType.gastrointestinal;
    case 'musculoskeletal':
    case 'misi\u0107no-ko\u0161tana':
      return DiseaseType.musculoskeletal;
    default:
      return DiseaseType.other;
  }
}

int diseaseTypeToApiValue(DiseaseType type) {
  switch (type) {
    case DiseaseType.cardiovascular:
      return 1;
    case DiseaseType.respiratory:
      return 2;
    case DiseaseType.neurological:
      return 3;
    case DiseaseType.endocrine:
      return 4;
    case DiseaseType.gastrointestinal:
      return 5;
    case DiseaseType.musculoskeletal:
      return 6;
    case DiseaseType.other:
      return 0;
  }
}

String diseaseTypeLabel(DiseaseType type) {
  switch (type) {
    case DiseaseType.cardiovascular:
      return 'Kardiovaskularna';
    case DiseaseType.respiratory:
      return 'Respiratorna';
    case DiseaseType.neurological:
      return 'Neurolo\u0161ka';
    case DiseaseType.endocrine:
      return 'Endokrina';
    case DiseaseType.gastrointestinal:
      return 'Gastrointestinalna';
    case DiseaseType.musculoskeletal:
      return 'Mi\u0161i\u0107no-ko\u0161tana';
    case DiseaseType.other:
      return 'Ostalo';
  }
}
