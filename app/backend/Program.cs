using Npgsql;

var builder = WebApplication.CreateBuilder(args);

var version = AppVersion.Resolve(Environment.GetEnvironmentVariable("APP_VERSION"));

if (Environment.GetEnvironmentVariable("SIMULATE_CRASH") == "true")
{
    throw new InvalidOperationException("SIMULATE_CRASH is enabled - starting the broken version for rollback practice.");
}

var connectionString = builder.Configuration.GetConnectionString("Postgres")
    ?? "Host=postgres;Database=demo;Username=postgres;Password=postgres";

var dataSource = NpgsqlDataSource.Create(connectionString);

await using (var connection = await dataSource.OpenConnectionAsync())
{
    await using var command = new NpgsqlCommand(
        """
        SELECT pg_advisory_xact_lock(18110420);
        CREATE TABLE IF NOT EXISTS deploy_history (
            id SERIAL PRIMARY KEY,
            version TEXT NOT NULL,
            deployed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
        );
        INSERT INTO deploy_history (version) VALUES (@version);
        """,
        connection);
    command.Parameters.AddWithValue("version", version);
    await command.ExecuteNonQueryAsync();
}

var app = builder.Build();

app.MapGet("/api/health", async () =>
{
    await using var command = dataSource.CreateCommand("SELECT 1");
    await command.ExecuteScalarAsync();
    return Results.Text("ok");
});

app.MapGet("/api/version", () => Results.Text(version));

app.MapGet("/api/deploys", async () =>
{
    var entries = new List<string>();
    await using var command = dataSource.CreateCommand(
        "SELECT version || ' @ ' || deployed_at::text FROM deploy_history ORDER BY id DESC LIMIT 20");
    await using var reader = await command.ExecuteReaderAsync();
    while (await reader.ReadAsync())
    {
        entries.Add(reader.GetString(0));
    }
    return Results.Json(entries);
});

app.Run();

public static class AppVersion
{
    public static string Resolve(string? configured) =>
        string.IsNullOrWhiteSpace(configured) ? "unknown" : configured;
}
