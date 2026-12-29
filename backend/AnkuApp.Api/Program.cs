using AnkuApp.Api.Data;
using AnkuApp.Api.Models;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;
using Microsoft.AspNetCore.Authentication.JwtBearer;
using Microsoft.IdentityModel.Tokens;
using System.Security.Claims;
using Microsoft.OpenApi;
using Microsoft.AspNetCore.Authorization;
using AnkuApp.Api.Content;
using AnkuApp.Api.Participation;

// Ayrı komut, demo verisini sunucuyu başlatmadan hazırlar.
var seedDemo = args.Contains("--seed-demo", StringComparer.Ordinal);
var builder = WebApplication.CreateBuilder(args.Where(arg => arg != "--seed-demo").ToArray());
if (seedDemo && !builder.Environment.IsDevelopment())
{
    throw new InvalidOperationException("Demo verisi yalnızca Development ortamında hazırlanabilir.");
}

builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseNpgsql(
        builder.Configuration.GetConnectionString("DefaultConnection")));

builder.Services.AddIdentityCore<ApplicationUser>(options =>
    {
        options.Lockout.MaxFailedAccessAttempts = 5;
        options.Lockout.DefaultLockoutTimeSpan = TimeSpan.FromMinutes(5);
    })
    .AddRoles<IdentityRole>()
    .AddEntityFrameworkStores<AppDbContext>();

var jwtKey = builder.Configuration["Jwt:Key"]
    ?? throw new InvalidOperationException(
        "JWT gizli anahtarı bulunamadı.");

builder.Services
    .AddAuthentication(JwtBearerDefaults.AuthenticationScheme)
    .AddJwtBearer(options =>
    {
        options.TokenValidationParameters =
            new TokenValidationParameters
            {
                ValidateIssuer = true,
                ValidIssuer =
                    builder.Configuration["Jwt:Issuer"],

                ValidateAudience = true,
                ValidAudience =
                    builder.Configuration["Jwt:Audience"],

                ValidateIssuerSigningKey = true,
                IssuerSigningKey = new SymmetricSecurityKey(
                    Convert.FromBase64String(jwtKey)),

                ValidateLifetime = true,
                ClockSkew = TimeSpan.FromMinutes(1),

                RoleClaimType = ClaimTypes.Role,
                NameClaimType = ClaimTypes.NameIdentifier
            };
    });

builder.Services.AddAuthorization();

builder.Services.Configure<ContentSourceOptions>(builder.Configuration.GetSection("ContentSources"));
builder.Services.AddSingleton(TimeProvider.System);
builder.Services.AddSingleton<ContentSyncGate>();
builder.Services.AddScoped<ContentSyncService>();
builder.Services.AddHttpClient<OfficialContentClient>(client =>
{
    client.Timeout = TimeSpan.FromSeconds(20);
    client.DefaultRequestHeaders.UserAgent.ParseAdd("AnkuApp/1.0 (+https://github.com/BerkayBozlar/Anku-App)");
}).ConfigurePrimaryHttpMessageHandler(() => new SocketsHttpHandler { AllowAutoRedirect = false });
builder.Services.AddHostedService<ContentRefreshWorker>();
builder.Services.AddSingleton<ParticipationDocumentStore>();


// Add services to the container.

builder.Services.AddControllers();
// Learn more about configuring OpenAPI at https://aka.ms/aspnet/openapi

builder.Services.AddOpenApi(options =>
{
    // Swagger'da Bearer JWT kimlik doğrulamasını tanımla.
    options.AddDocumentTransformer((document, context, cancellationToken) =>
    {
        document.Info.Title = "AnküApp API";
        document.Info.Description =
            "Ankara Üniversitesi kampüs uygulaması ve yönetim portalı. " +
            "POST /api/auth/login ile oturum açın ve accessToken değerini Authorize alanına yapıştırın. " +
            "Kullanıcı rolü ve kayıt sahipliği, işlem sırasında ayrıca denetlenir.";
        document.Components ??= new OpenApiComponents();

        document.Components.SecuritySchemes ??=
            new Dictionary<string, IOpenApiSecurityScheme>();

        document.Components.SecuritySchemes["Bearer"] =
            new OpenApiSecurityScheme
            {
                Type = SecuritySchemeType.Http,
                Scheme = "bearer",
                BearerFormat = "JWT"
            };

        return Task.CompletedTask;
    });

    // Yalnızca [Authorize] gerektiren endpoint'leri işaretle.
    options.AddOperationTransformer((operation, context, cancellationToken) =>
    {
        var metadata =
            context.Description.ActionDescriptor.EndpointMetadata;

        var authorization = metadata.OfType<IAuthorizeData>().ToArray();

        var allowsAnonymous = metadata
            .OfType<IAllowAnonymous>()
            .Any();

        if (authorization.Length > 0 && !allowsAnonymous)
        {
            operation.Security ??= [];

            operation.Security.Add(new OpenApiSecurityRequirement
            {
                [new OpenApiSecuritySchemeReference(
                    "Bearer", context.Document)] = []
            });

            operation.Responses ??= new OpenApiResponses();
            operation.Responses.TryAdd("401", new OpenApiResponse
            {
                Description = "Geçerli bir JWT oturumu gerekli."
            });

            var roleGroups = authorization.Where(data => !string.IsNullOrWhiteSpace(data.Roles))
                .Select(data => string.Join(" veya ", data.Roles!.Split(',', StringSplitOptions.TrimEntries)))
                .Distinct()
                .ToArray();
            if (roleGroups.Length > 0)
            {
                var roles = roleGroups.Length == 1 ? roleGroups[0]
                    : string.Join(" ve ", roleGroups.Select(group => $"({group})"));
                operation.Description = string.IsNullOrWhiteSpace(operation.Description)
                    ? $"Gerekli rol: {roles}."
                    : $"{operation.Description}\n\nGerekli rol: {roles}.";
                operation.Responses.TryAdd("403", new OpenApiResponse
                {
                    Description = "Bu işlem için yetkiniz yok."
                });
            }
        }

        return Task.CompletedTask;
    });
});


var app = builder.Build();

using (var scope = app.Services.CreateScope())
{
    var roleManager = scope.ServiceProvider
        .GetRequiredService<RoleManager<IdentityRole>>();

    string[] roles =
    {
        "Yönetici",
        "Kulüp Yetkilisi",
        "Öğrenci"
    };

    foreach (var role in roles)
    {
        if (!await roleManager.RoleExistsAsync(role))
        {
            var result = await roleManager.CreateAsync(
                new IdentityRole(role));

            if (!result.Succeeded)
            {
                throw new Exception(
                    $"Rol oluşturulamadı: {role}");
            }
        }
    }
}

if (app.Environment.IsDevelopment())
{
    using var scope = app.Services.CreateScope();

    var userManager = scope.ServiceProvider
        .GetRequiredService<UserManager<ApplicationUser>>();

    var testAccounts = new[]
    {
        new
        {
            Email = "admin@ankuapp.test",
            FullName = "Test Yönetici",
            Role = "Yönetici",
            PasswordKey = "Seed:AdminPassword"
        },
        new
        {
            Email = "kulup@ankuapp.test",
            FullName = "Test Kulüp Yetkilisi",
            Role = "Kulüp Yetkilisi",
            PasswordKey = "Seed:ClubPassword"
        },
        new
        {
            Email = "ogrenci@ankuapp.test",
            FullName = "Test Öğrenci",
            Role = "Öğrenci",
            PasswordKey = "Seed:StudentPassword"
        }
    };

    foreach (var account in testAccounts)
    {
        var password = app.Configuration[account.PasswordKey];

        if (string.IsNullOrWhiteSpace(password))
        {
            Console.WriteLine(
                $"Test hesabı atlandı: {account.Email}");
            continue;
        }

        var existingUser =
            await userManager.FindByEmailAsync(account.Email);

        if (existingUser != null)
        {
            if (!await userManager.IsInRoleAsync(
                existingUser, account.Role))
            {
                throw new InvalidOperationException(
                    $"{account.Email} zaten kayıtlı fakat beklenen role sahip değil.");
            }

            continue;
        }

        var user = new ApplicationUser
        {
            UserName = account.Email,
            Email = account.Email,
            FullName = account.FullName
        };

        var createResult =
            await userManager.CreateAsync(user, password);

        if (!createResult.Succeeded)
        {
            throw new InvalidOperationException(
                string.Join("; ",
                    createResult.Errors.Select(e => e.Description)));
        }

        var roleResult =
            await userManager.AddToRoleAsync(user, account.Role);

        if (!roleResult.Succeeded)
        {
            throw new InvalidOperationException(
                string.Join("; ",
                    roleResult.Errors.Select(e => e.Description)));
        }

        Console.WriteLine(
            $"Test hesabı oluşturuldu: {account.Email}");
    }
}


if (seedDemo)
{
    using var scope = app.Services.CreateScope();
    await DemoDataSeeder.SeedAsync(scope.ServiceProvider);
    await app.DisposeAsync();
    return;
}

if (app.Environment.IsDevelopment())
{
    app.MapOpenApi();

    app.UseSwaggerUI(options =>
    {
        options.SwaggerEndpoint(
            "/openapi/v1.json",
            "AnküApp API v1");
    });
}

app.UseHttpsRedirection();

app.UseAuthentication();

app.UseAuthorization();

app.MapControllers();

app.MapGet("/api/health", () =>
    TypedResults.Ok(new
    {
        status = "ok",
        application = "AnkuApp.Api"
    }))
    .WithSummary("API'nin çalıştığını kontrol eder.");
    
app.Run();
