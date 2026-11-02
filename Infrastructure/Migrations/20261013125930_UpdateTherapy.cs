using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class UpdateTherapy : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<string>(name: "MedicationInfo", table: "Therapies", type: "nvarchar(max)", nullable: true);
            migrationBuilder.AddColumn<bool>(name: "ReminderEmailEnabled", table: "Therapies", type: "bit", nullable: false, defaultValue: false);
            migrationBuilder.AddColumn<string>(name: "ReminderMessage", table: "Therapies", type: "nvarchar(max)", nullable: true);
            migrationBuilder.AddColumn<string>(name: "ReminderTime", table: "Therapies", type: "nvarchar(max)", nullable: true);
            migrationBuilder.AddColumn<string>(name: "ReminderTitle", table: "Therapies", type: "nvarchar(max)", nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(name: "MedicationInfo", table: "Therapies");
            migrationBuilder.DropColumn(name: "ReminderEmailEnabled", table: "Therapies");
            migrationBuilder.DropColumn(name: "ReminderMessage", table: "Therapies");
            migrationBuilder.DropColumn(name: "ReminderTime", table: "Therapies");
            migrationBuilder.DropColumn(name: "ReminderTitle", table: "Therapies");
        }
    }
}
