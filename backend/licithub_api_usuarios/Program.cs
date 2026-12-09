using System.Data;
using System.Text;
using System.Threading.RateLimiting;
using licithub_api_usuarios.Configuration;
using licithub_api_usuarios.Data;
using licithub_api_usuarios.Middleware;
using licithub_api_usuarios.Models;
using licithub_api_usuarios.Services;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;
using Microsoft.IdentityModel.Tokens;
using MySqlConnector;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddCors(options =>
{
    options.AddPolicy("Frontend", policy =>
    {
        policy.SetIsOriginAllowed(origem =>
            Uri.TryCreate(origem, UriKind.Absolute, out var uri) && uri.IsLoopback)
            .AllowAnyMethod()
            .AllowAnyHeader();
    });
});

// Rate Limiting anti-força bruta e proteção do Cofre Sensível
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;

    options.AddPolicy("auth", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            partitionKey: httpContext.Connection.RemoteIpAddress?.ToString() ?? "loopback",
            factory: _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 30,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0
            }));

    options.AddPolicy("cofre", httpContext =>
        RateLimitPartition.GetFixedWindowLimiter(
            partitionKey: httpContext.User.Identity?.Name ?? httpContext.Connection.RemoteIpAddress?.ToString() ?? "anon",
            factory: _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 60,
                Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0
            }));
});

builder.Services.AddOpenApi();
builder.Services.AddControllers();
builder.Services.AddProblemDetails();
builder.Services.AddHttpClient("MercadoPago", client =>
{
    client.BaseAddress = new Uri("https://api.mercadopago.com/");
    client.Timeout = TimeSpan.FromSeconds(20);
});

var connectionString = builder.Configuration.GetConnectionString("DefaultConnection")
    ?? throw new InvalidOperationException("ConnectionStrings:DefaultConnection não configurada.");

var cofreConnectionString = builder.Configuration.GetConnectionString("CofreConnection")
    ?? throw new InvalidOperationException("ConnectionStrings:CofreConnection não configurada.");

var serverVersion = new MySqlServerVersion(new Version(8, 0, 36));

builder.Services.AddDbContext<ContextoBanco>(options =>
    options.UseMySql(connectionString, serverVersion));

builder.Services.AddDbContext<ContextoCofre>(options =>
    options.UseMySql(cofreConnectionString, serverVersion));

builder.Services.AddOptions<JwtOptions>()
    .Bind(builder.Configuration.GetSection(JwtOptions.SectionName))
    .Validate(options => !string.IsNullOrWhiteSpace(options.Key) && options.Key.Length >= 32,
        "Jwt:Key deve possuir pelo menos 32 caracteres.")
    .ValidateOnStart();

builder.Services.Configure<CofreSecurityOptions>(
    builder.Configuration.GetSection(CofreSecurityOptions.SectionName));

var jwtConfiguration = builder.Configuration.GetSection(JwtOptions.SectionName);
var jwtKey = jwtConfiguration["Key"]!;

builder.Services.AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters = new TokenValidationParameters
        {
            ValidateIssuerSigningKey = true,
            IssuerSigningKey = new SymmetricSecurityKey(Encoding.UTF8.GetBytes(jwtKey)),
            ValidateIssuer = true,
            ValidIssuer = jwtConfiguration["Issuer"] ?? "licithub",
            ValidateAudience = true,
            ValidAudience = jwtConfiguration["Audience"] ?? "licithub",
            ValidateLifetime = true,
            ClockSkew = TimeSpan.FromSeconds(30)
        };
    });

builder.Services.AddAuthorization();
builder.Services.AddSingleton<ICriptografiaCofreService, CriptografiaCofreService>();
builder.Services.AddScoped<IAuthService, AuthService>();
builder.Services.AddScoped<ICofreEmpresaService, CofreEmpresaService>();
builder.Services.AddExceptionHandler<ApiExceptionHandler>();

var app = builder.Build();

await InicializarBancosEAdminPadraoAsync(app, cofreConnectionString);

if (app.Environment.IsDevelopment())
    app.MapOpenApi();
else
    app.UseHttpsRedirection();

// Cabeçalhos de endurecimento de segurança (OWASP)
app.Use(async (context, next) =>
{
    context.Response.Headers["X-Content-Type-Options"] = "nosniff";
    context.Response.Headers["X-Frame-Options"] = "DENY";
    context.Response.Headers["Referrer-Policy"] = "no-referrer";
    context.Response.Headers["X-Permitted-Cross-Domain-Policies"] = "none";
    context.Response.Headers["Content-Security-Policy"] = "default-src 'none'; frame-ancestors 'none'";
    if (!app.Environment.IsDevelopment())
    {
        context.Response.Headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains";
    }
    await next();
});

app.UseExceptionHandler();
app.UseCors("Frontend");
app.UseRateLimiter();
app.UseAuthentication();
app.UseAuthorization();
app.MapControllers();

app.Run();

static async Task InicializarBancosEAdminPadraoAsync(WebApplication app, string cofreConnStr)
{
    const string emailAdmin = "admin@licithub.com";
    const string senhaAdmin = "Admin@123";
    const string cnpjAdmin = "00000000000191";
    const string razaoAdmin = "LicitHub Admin LTDA";

    try
    {
        // 1. Garante existência do banco isolado `db_licitacoes_cofre` e suas tabelas
        var builderCofre = new MySqlConnectionStringBuilder(cofreConnStr);
        var dbCofreNome = string.IsNullOrWhiteSpace(builderCofre.Database)
            ? "db_licitacoes_cofre"
            : builderCofre.Database;
        builderCofre.Database = string.Empty;

        await using (var connRoot = new MySqlConnection(builderCofre.ConnectionString))
        {
            await connRoot.OpenAsync();
            await using var cmdDb = new MySqlCommand(
                $"CREATE DATABASE IF NOT EXISTS `{dbCofreNome}` CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;",
                connRoot);
            await cmdDb.ExecuteNonQueryAsync();
        }

        await using (var connCofre = new MySqlConnection(cofreConnStr))
        {
            await connCofre.OpenAsync();
            await using var cmdTabelasCofre = new MySqlCommand(@"
                CREATE TABLE IF NOT EXISTS tb_cofre_empresas (
                  id_cofre BIGINT NOT NULL AUTO_INCREMENT,
                  cd_cofre_uuid CHAR(36) NOT NULL,
                  hs_cnpj_blind CHAR(64) NOT NULL,
                  hs_cpf_responsavel_blind CHAR(64) NULL,
                  ct_dados_identificacao LONGBLOB NOT NULL,
                  ct_dados_responsavel LONGBLOB NOT NULL,
                  ct_dados_estrategicos LONGBLOB NOT NULL,
                  nr_versao_chave SMALLINT NOT NULL DEFAULT 1,
                  fl_onboarding_concluido TINYINT(1) NOT NULL DEFAULT 0,
                  fl_anonimizado TINYINT(1) NOT NULL DEFAULT 0,
                  dh_criacao DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
                  dh_atualizacao DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                  dh_anonimizacao DATETIME NULL,
                  PRIMARY KEY (id_cofre),
                  UNIQUE KEY uq_cofre_uuid (cd_cofre_uuid),
                  UNIQUE KEY uq_cofre_cnpj_blind (hs_cnpj_blind),
                  KEY ix_cofre_cpf_blind (hs_cpf_responsavel_blind)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

                CREATE TABLE IF NOT EXISTS tb_cofre_consentimentos (
                  id_consentimento BIGINT NOT NULL AUTO_INCREMENT,
                  cd_cofre_uuid CHAR(36) NOT NULL,
                  tp_finalidade VARCHAR(40) NOT NULL,
                  vs_termo VARCHAR(30) NOT NULL,
                  hs_texto_termo CHAR(64) NOT NULL,
                  nm_assinante VARCHAR(150) NULL,
                  fl_concedido TINYINT(1) NOT NULL DEFAULT 1,
                  ds_ip_mascarado VARCHAR(45) NULL,
                  hs_ip_origem CHAR(64) NULL,
                  ds_user_agent VARCHAR(255) NULL,
                  dh_registro DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
                  dh_revogacao DATETIME NULL,
                  PRIMARY KEY (id_consentimento),
                  KEY ix_consentimentos_uuid_finalidade (cd_cofre_uuid, tp_finalidade, dh_registro)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

                CREATE TABLE IF NOT EXISTS tb_cofre_auditoria (
                  id_auditoria BIGINT NOT NULL AUTO_INCREMENT,
                  cd_cofre_uuid CHAR(36) NOT NULL,
                  id_usuario_ator BIGINT NOT NULL,
                  tp_operacao VARCHAR(45) NOT NULL,
                  ds_detalhe VARCHAR(300) NULL,
                  hs_ip_origem CHAR(64) NULL,
                  ds_user_agent VARCHAR(255) NULL,
                  dh_ocorrencia DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
                  PRIMARY KEY (id_auditoria),
                  KEY ix_auditoria_uuid_data (cd_cofre_uuid, dh_ocorrencia),
                  KEY ix_auditoria_usuario_data (id_usuario_ator, dh_ocorrencia)
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;", connCofre);
            await cmdTabelasCofre.ExecuteNonQueryAsync();
        }

        // 2. Migração segura no banco operacional (`tb_empresas`) + conta Admin padrão
        using var scope = app.Services.CreateScope();
        var contexto = scope.ServiceProvider.GetRequiredService<ContextoBanco>();
        var conn = (MySqlConnection)contexto.Database.GetDbConnection();
        if (conn.State != ConnectionState.Open)
            await conn.OpenAsync();

        await GarantirColunaEmpresaAsync(conn, "cd_cofre_uuid", "CHAR(36) NULL");
        await GarantirColunaEmpresaAsync(conn, "fl_onboarding_concluido", "TINYINT(1) NOT NULL DEFAULT 0");

        var usuario = await contexto.Usuarios.SingleOrDefaultAsync(u => u.Email == emailAdmin);
        if (usuario is null)
        {
            usuario = new Usuario
            {
                Nome = "Administrador LicitHub",
                Email = emailAdmin,
                HashSenha = BCrypt.Net.BCrypt.HashPassword(senhaAdmin),
                DataCriacao = DateTime.UtcNow,
                Ativo = true
            };
            contexto.Usuarios.Add(usuario);
            await contexto.SaveChangesAsync();
        }

        await using var cmdEmpresa = conn.CreateCommand();
        cmdEmpresa.CommandText = @"
            INSERT INTO tb_empresas (nr_cnpj, nm_razao_social, tp_porte, cd_cofre_uuid, fl_onboarding_concluido)
            VALUES (@Cnpj, @RazaoSocial, 'EPP', @UuidAdmin, 1)
            ON DUPLICATE KEY UPDATE
                nm_razao_social = VALUES(nm_razao_social),
                fl_onboarding_concluido = 1,
                cd_cofre_uuid = COALESCE(cd_cofre_uuid, VALUES(cd_cofre_uuid));
            SELECT id_empresa FROM tb_empresas WHERE nr_cnpj = @Cnpj LIMIT 1;";
        cmdEmpresa.Parameters.AddWithValue("@Cnpj", cnpjAdmin);
        cmdEmpresa.Parameters.AddWithValue("@RazaoSocial", razaoAdmin);
        cmdEmpresa.Parameters.AddWithValue("@UuidAdmin", Guid.NewGuid().ToString("D"));

        var idEmpresa = Convert.ToInt64(await cmdEmpresa.ExecuteScalarAsync());

        await using var cmdVinculo = conn.CreateCommand();
        cmdVinculo.CommandText = @"
            INSERT INTO tb_empresas_usuarios (id_empresa, id_usuario, tp_papel, st_vinculo)
            VALUES (@IdEmpresa, @IdUsuario, 'ADMIN', 'ATIVO')
            ON DUPLICATE KEY UPDATE st_vinculo = 'ATIVO', tp_papel = 'ADMIN';";
        cmdVinculo.Parameters.AddWithValue("@IdEmpresa", idEmpresa);
        cmdVinculo.Parameters.AddWithValue("@IdUsuario", usuario.Id);
        await cmdVinculo.ExecuteNonQueryAsync();
    }
    catch (Exception ex)
    {
        app.Logger.LogWarning(ex, "Aviso na inicialização dos bancos/admin padrão (verifique se o MySQL está ativo).");
    }
}

static async Task GarantirColunaEmpresaAsync(MySqlConnection conn, string nomeColuna, string definicaoSql)
{
    await using var cmdCheck = new MySqlCommand(@"
        SELECT COUNT(*)
        FROM INFORMATION_SCHEMA.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = 'tb_empresas'
          AND COLUMN_NAME = @Coluna;", conn);
    cmdCheck.Parameters.AddWithValue("@Coluna", nomeColuna);
    var existe = Convert.ToInt32(await cmdCheck.ExecuteScalarAsync()) > 0;
    if (!existe)
    {
        await using var cmdAlter = new MySqlCommand(
            $"ALTER TABLE tb_empresas ADD COLUMN {nomeColuna} {definicaoSql};",
            conn);
        await cmdAlter.ExecuteNonQueryAsync();
    }
}
