using HealthTrack.ModelTrainer;
using Microsoft.ML;
using HealthTrack.ML;

// Model se čuva u ModelArtifacts folderu projekta, a ne u bin\Debug.
var projectDirectory = new DirectoryInfo(AppContext.BaseDirectory);
while (projectDirectory is not null && !projectDirectory.GetFiles("*.csproj").Any())
    projectDirectory = projectDirectory.Parent;

var artifactsDirectory = Path.Combine(
    projectDirectory?.FullName ?? Directory.GetCurrentDirectory(),
    "ModelArtifacts"
);
Directory.CreateDirectory(artifactsDirectory);

if (args.Contains("--provjeri-model"))
{
   var modelPathCheck = Path.Combine(artifactsDirectory, "heart-risk-model.zip");

    if (!File.Exists(modelPathCheck))
    {
        Console.Error.WriteLine($"Model nije pronađen: {modelPathCheck}");
        return;
    }

    var context = new MLContext();
    var ucitaniModel = context.Model.Load(modelPathCheck, out _);

    var predictionEngine = context.Model
        .CreatePredictionEngine<HeartRiskModelInput, HeartRiskPrediction>(
            ucitaniModel
        );

    // Izmišljeni podaci, samo za tehničku provjeru.
    var primjer = new HeartRiskModelInput
    {
        Male = 1,
        Age = 50,
        SystolicBloodPressure = 130,
        DiastolicBloodPressure = 80,
        Bmi = 25
    };

    var rezultat = predictionEngine.Predict(primjer);

    if (!float.IsFinite(rezultat.Probability) ||
        rezultat.Probability < 0 ||
        rezultat.Probability > 1)
    {
        Console.Error.WriteLine("Model je vratio neispravnu vjerovatnoću.");
        return;
    }

    Console.WriteLine("Model je uspješno učitan.");
    Console.WriteLine($"Probna procjena: {rezultat.Probability:P2}");

    return;
}

var dataDirectory = Path.Combine(
    projectDirectory?.FullName ?? Directory.GetCurrentDirectory(),
    "Data"
);
var trainingPath = Path.Combine(dataDirectory, "framingham_trening.csv");

if (!File.Exists(trainingPath))
{
    Console.Error.WriteLine($"Trening fajl nije pronađen: {trainingPath}");
    return;
}

// MLContext je polazna tačka za rad s ML.NET-om.
var mlContext = new MLContext(seed: 42);

// Učitaj CSV prema redoslijedu kolona u HeartRiskData klasi.
var trainingData = mlContext.Data.LoadFromTextFile<HeartRiskData>(
    path: trainingPath,
    hasHeader: true,
    separatorChar: ',',
    allowQuoting: true
);

// Pretvori podatke u listu kako bismo provjerili sadržaj.
var rows = mlContext.Data
    .CreateEnumerable<HeartRiskData>(trainingData, reuseRowObject: false)
    .ToList();

Console.WriteLine($"Broj trening zapisa: {rows.Count}");
Console.WriteLine($"Ishod 0: {rows.Count(row => row.TenYearChd == 0)}");
Console.WriteLine($"Ishod 1: {rows.Count(row => row.TenYearChd == 1)}");

// Provjeri da su sve ciljne oznake očekivane.
if (rows.Any(row => row.TenYearChd != 0 && row.TenYearChd != 1))
{
    Console.Error.WriteLine("Pronađena je ciljna oznaka koja nije 0 ili 1.");
    return;
}

// Pretvori svaki CSV red u ulaz za model.
var modelRows = rows.Select(row => new HeartRiskModelInput
{
    Male = row.Male,
    Age = row.Age,
    SystolicBloodPressure = row.SystolicBloodPressure,
    DiastolicBloodPressure = row.DiastolicBloodPressure,
    Bmi = row.Bmi,
    Label = row.TenYearChd == 1
}).ToList();

// Pripremi podatke u formatu koji ML.NET koristi.
var modelTrainingData = mlContext.Data.LoadFromEnumerable(modelRows);

var split = mlContext.Data.TrainTestSplit(
    modelTrainingData,
    testFraction: 0.2,
    seed: 42
);

var trainingSubset = split.TrainSet;
var validationSet = split.TestSet;

Console.WriteLine($"Pripremljeno za model: {modelRows.Count}");
Console.WriteLine($"Label false: {modelRows.Count(row => !row.Label)}");
Console.WriteLine($"Label true: {modelRows.Count(row => row.Label)}");

// Spoji ulazne podatke u jedan vektor karakteristika.
var pipeline = mlContext.Transforms.Concatenate(
        "Features",
        nameof(HeartRiskModelInput.Male),
        nameof(HeartRiskModelInput.Age),
        nameof(HeartRiskModelInput.SystolicBloodPressure),
        nameof(HeartRiskModelInput.DiastolicBloodPressure),
        nameof(HeartRiskModelInput.Bmi)
    )
    .Append(mlContext.Transforms.NormalizeMeanVariance("Features"))
    .Append(mlContext.BinaryClassification.Trainers.SdcaLogisticRegression(
        labelColumnName: nameof(HeartRiskModelInput.Label),
        featureColumnName: "Features"
    ));

Console.WriteLine("Treniranje modela je započelo...");

var model = pipeline.Fit(trainingSubset);

Console.WriteLine("Treniranje modela je završeno.");

// Provjeri koliko pozitivnih ishoda ima u validacijskom skupu.
var validationRows = mlContext.Data
    .CreateEnumerable<HeartRiskModelInput>(
        validationSet,
        reuseRowObject: false
    )
    .ToList();

Console.WriteLine($"Validacijskih zapisa: {validationRows.Count}");
Console.WriteLine($"Pozitivnih ishoda: {validationRows.Count(row => row.Label)}");

// Primijeni model na podatke koje nije koristio za treniranje.
var predictions = model.Transform(validationSet);

var metrics = mlContext.BinaryClassification.Evaluate(
    predictions,
    labelColumnName: nameof(HeartRiskModelInput.Label)
);

Console.WriteLine($"Tačnost: {metrics.Accuracy:P2}");
Console.WriteLine($"Osjetljivost: {metrics.PositiveRecall:P2}");
Console.WriteLine($"Specifičnost: {metrics.NegativeRecall:P2}");
Console.WriteLine($"AUC: {metrics.AreaUnderRocCurve:F3}");

var rezultati = mlContext.Data
    .CreateEnumerable<HeartRiskEvaluation>(
        predictions,
        reuseRowObject: false
    )
    .ToList();

float[] pragovi = { 0.10f, 0.15f, 0.20f, 0.30f, 0.50f };

foreach (var prag in pragovi)
{
    var tacnoPozitivni = rezultati.Count(
        r => r.Label && r.Probability >= prag
    );

    var laznoNegativni = rezultati.Count(
        r => r.Label && r.Probability < prag
    );

    var laznoPozitivni = rezultati.Count(
        r => !r.Label && r.Probability >= prag
    );

    var tacnoNegativni = rezultati.Count(
        r => !r.Label && r.Probability < prag
    );

    var osjetljivost = (double)tacnoPozitivni /
        (tacnoPozitivni + laznoNegativni);

    var specificnost = (double)tacnoNegativni /
        (tacnoNegativni + laznoPozitivni);

    Console.WriteLine(
        $"Prag {prag:P0}: " +
        $"osjetljivost {osjetljivost:P2}, " +
        $"specifičnost {specificnost:P2}, " +
        $"prepoznato {tacnoPozitivni}, " +
        $"propušteno {laznoNegativni}, " +
        $"lažno pozitivno {laznoPozitivni}"
    );
}

Console.WriteLine("\nProvjera kalibracije:");

if (rezultati.Any(r =>
    !float.IsFinite(r.Probability) ||
    r.Probability < 0 ||
    r.Probability > 1))
{
    Console.Error.WriteLine("Pronađena je neispravna vjerovatnoća.");
    return;
}

for (int i = 0; i < 10; i++)
{
    double donja = i / 10.0;
    double gornja = (i + 1) / 10.0;

    var grupa = rezultati.Where(r =>
        r.Probability >= donja &&
        (i == 9 ? r.Probability <= gornja : r.Probability < gornja)
    ).ToList();

    if (grupa.Count == 0)
    {
        continue;
    }

    double prosjecnaVjerovatnoca = grupa.Average(r => r.Probability);
    double stvarniUdio = grupa.Count(r => r.Label) / (double)grupa.Count;

    Console.WriteLine(
        $"Raspon {donja:P0}–{gornja:P0}: " +
        $"broj {grupa.Count}, " +
        $"prosječna procjena {prosjecnaVjerovatnoca:P1}, " +
        $"stvarni udio ishoda {stvarniUdio:P1}"
    );
}

// Udio pozitivnih ishoda u podacima na kojima je model treniran.
var trainingRows = mlContext.Data
    .CreateEnumerable<HeartRiskModelInput>(
        trainingSubset,
        reuseRowObject: false
    )
    .ToList();

double osnovniRizik =
    trainingRows.Count(r => r.Label) / (double)trainingRows.Count;

// Brierov rezultat modela na validacijskom skupu.
double brierModel = rezultati.Average(r =>
{
    double ishod = r.Label ? 1.0 : 0.0;
    return Math.Pow(r.Probability - ishod, 2);
});

// Brierov rezultat kada svima dodijelimo isti osnovni rizik.
double brierOsnovni = rezultati.Average(r =>
{
    double ishod = r.Label ? 1.0 : 0.0;
    return Math.Pow(osnovniRizik - ishod, 2);
});

Console.WriteLine($"\nOsnovni rizik iz treninga: {osnovniRizik:P2}");
Console.WriteLine($"Brier modela: {brierModel:F4}");
Console.WriteLine($"Brier osnovne procjene: {brierOsnovni:F4}");

var testPath = Path.Combine(dataDirectory, "framingham_test.csv");

if (!File.Exists(testPath))
{
    Console.Error.WriteLine($"Testni fajl nije pronađen: {testPath}");
    return;
}

// Učitaj izdvojeni testni skup.
var testData = mlContext.Data.LoadFromTextFile<HeartRiskData>(
    path: testPath,
    hasHeader: true,
    separatorChar: ',',
    allowQuoting: true
);

var testRows = mlContext.Data
    .CreateEnumerable<HeartRiskData>(testData, reuseRowObject: false)
    .ToList();

if (testRows.Count == 0 ||
    testRows.Any(row => row.TenYearChd != 0 && row.TenYearChd != 1))
{
    Console.Error.WriteLine("Testni podaci su prazni ili sadrže neispravnu oznaku.");
    return;
}

// Pripremi testne podatke na isti način kao trening podatke.
var testModelRows = testRows.Select(row => new HeartRiskModelInput
{
    Male = row.Male,
    Age = row.Age,
    SystolicBloodPressure = row.SystolicBloodPressure,
    DiastolicBloodPressure = row.DiastolicBloodPressure,
    Bmi = row.Bmi,
    Label = row.TenYearChd == 1
}).ToList();

var testModelData = mlContext.Data.LoadFromEnumerable(testModelRows);

// Primijeni već istrenirani model; ne treniraj ga na testnom skupu.
var testPredictions = model.Transform(testModelData);

var testMetrics = mlContext.BinaryClassification.Evaluate(
    testPredictions,
    labelColumnName: nameof(HeartRiskModelInput.Label)
);

var testResults = mlContext.Data
    .CreateEnumerable<HeartRiskEvaluation>(
        testPredictions,
        reuseRowObject: false
    )
    .ToList();

if (testResults.Any(r =>
    !float.IsFinite(r.Probability) ||
    r.Probability < 0 ||
    r.Probability > 1))
{
    Console.Error.WriteLine("Test sadrži neispravnu vjerovatnoću.");
    return;
}

double testBrier = testResults.Average(r =>
{
    double ishod = r.Label ? 1.0 : 0.0;
    return Math.Pow(r.Probability - ishod, 2);
});

Console.WriteLine("\nZavršna provjera na testnom skupu:");
Console.WriteLine($"Broj zapisa: {testResults.Count}");
Console.WriteLine($"Pozitivnih ishoda: {testResults.Count(r => r.Label)}");
Console.WriteLine($"Tačnost: {testMetrics.Accuracy:P2}");
Console.WriteLine($"Osjetljivost: {testMetrics.PositiveRecall:P2}");
Console.WriteLine($"Specifičnost: {testMetrics.NegativeRecall:P2}");
Console.WriteLine($"AUC: {testMetrics.AreaUnderRocCurve:F3}");
Console.WriteLine($"Brier modela: {testBrier:F4}");

// Sačuvaj istrenirani model zajedno s pripremom ulaznih podataka.
var modelPath = Path.Combine(
    artifactsDirectory,
    "heart-risk-model.zip"
);

if (File.Exists(modelPath))
{
    Console.Error.WriteLine(
        $"Model već postoji i neće biti prepisan: {modelPath}"
    );
    return;
}

mlContext.Model.Save(
    model,
    modelTrainingData.Schema,
    modelPath
);

Console.WriteLine($"\nModel je sačuvan: {modelPath}");