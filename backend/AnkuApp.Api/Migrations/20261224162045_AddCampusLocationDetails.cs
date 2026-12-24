using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace AnkuApp.Api.Migrations
{
    /// <inheritdoc />
    public partial class AddCampusLocationDetails : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AlterColumn<string>(
                name: "Type",
                table: "CampusLocations",
                type: "character varying(30)",
                maxLength: 30,
                nullable: true,
                oldClrType: typeof(string),
                oldType: "text",
                oldNullable: true);

            migrationBuilder.AlterColumn<string>(
                name: "Name",
                table: "CampusLocations",
                type: "character varying(150)",
                maxLength: 150,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "text");

            migrationBuilder.AlterColumn<string>(
                name: "Campus",
                table: "CampusLocations",
                type: "character varying(50)",
                maxLength: 50,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "text");

            migrationBuilder.AlterColumn<string>(
                name: "AccessibilityInfo",
                table: "CampusLocations",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true,
                oldClrType: typeof(string),
                oldType: "text",
                oldNullable: true);

            migrationBuilder.AddColumn<string>(
                name: "Description",
                table: "CampusLocations",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SourceUrl",
                table: "CampusLocations",
                type: "character varying(500)",
                maxLength: 500,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "WheelchairAccess",
                table: "CampusLocations",
                type: "character varying(10)",
                maxLength: 10,
                nullable: false,
                defaultValue: "Unknown");

            migrationBuilder.CreateIndex(
                name: "IX_CampusLocations_Campus_Name",
                table: "CampusLocations",
                columns: new[] { "Campus", "Name" },
                unique: true);

            // Id verilmez; veritabanı üretir, böylece var olan konumlarla çakışmaz.
            foreach (var row in TandoganLocations.All)
            {
                migrationBuilder.InsertData(
                    table: "CampusLocations",
                    columns: new[] { "Name", "Campus", "Type", "Description", "Latitude", "Longitude", "WheelchairAccess", "SourceUrl" },
                    values: new object[] { row.Name, "Tandoğan", row.Type, row.Description, row.Latitude, row.Longitude, row.WheelchairAccess, row.SourceUrl });
            }
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            foreach (var row in TandoganLocations.All)
            {
                migrationBuilder.DeleteData(
                    table: "CampusLocations",
                    keyColumns: new[] { "Campus", "Name" },
                    keyValues: new object[] { "Tandoğan", row.Name });
            }

            migrationBuilder.DropIndex(
                name: "IX_CampusLocations_Campus_Name",
                table: "CampusLocations");

            migrationBuilder.DropColumn(
                name: "Description",
                table: "CampusLocations");

            migrationBuilder.DropColumn(
                name: "SourceUrl",
                table: "CampusLocations");

            migrationBuilder.DropColumn(
                name: "WheelchairAccess",
                table: "CampusLocations");

            migrationBuilder.AlterColumn<string>(
                name: "Type",
                table: "CampusLocations",
                type: "text",
                nullable: true,
                oldClrType: typeof(string),
                oldType: "character varying(30)",
                oldMaxLength: 30,
                oldNullable: true);

            migrationBuilder.AlterColumn<string>(
                name: "Name",
                table: "CampusLocations",
                type: "text",
                nullable: false,
                oldClrType: typeof(string),
                oldType: "character varying(150)",
                oldMaxLength: 150);

            migrationBuilder.AlterColumn<string>(
                name: "Campus",
                table: "CampusLocations",
                type: "text",
                nullable: false,
                oldClrType: typeof(string),
                oldType: "character varying(50)",
                oldMaxLength: 50);

            migrationBuilder.AlterColumn<string>(
                name: "AccessibilityInfo",
                table: "CampusLocations",
                type: "text",
                nullable: true,
                oldClrType: typeof(string),
                oldType: "character varying(500)",
                oldMaxLength: 500,
                oldNullable: true);
        }
    }
}
