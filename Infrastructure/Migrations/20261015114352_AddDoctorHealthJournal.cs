using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddDoctorHealthJournal : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AlterColumn<string>(
                name: "PatientId",
                table: "HealthJournals",
                type: "nvarchar(450)",
                nullable: true,
                oldClrType: typeof(string),
                oldType: "nvarchar(450)");

            migrationBuilder.AddColumn<string>(
                name: "DoctorId",
                table: "HealthJournals",
                type: "nvarchar(450)",
                nullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_HealthJournals_DoctorId",
                table: "HealthJournals",
                column: "DoctorId");

            migrationBuilder.AddForeignKey(
                name: "FK_HealthJournals_AspNetUsers_DoctorId",
                table: "HealthJournals",
                column: "DoctorId",
                principalTable: "AspNetUsers",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_HealthJournals_AspNetUsers_DoctorId",
                table: "HealthJournals");

            migrationBuilder.DropIndex(
                name: "IX_HealthJournals_DoctorId",
                table: "HealthJournals");

            migrationBuilder.DropColumn(
                name: "DoctorId",
                table: "HealthJournals");

            migrationBuilder.AlterColumn<string>(
                name: "PatientId",
                table: "HealthJournals",
                type: "nvarchar(450)",
                nullable: false,
                defaultValue: "",
                oldClrType: typeof(string),
                oldType: "nvarchar(450)",
                oldNullable: true);
        }
    }
}
