using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddTherapyReminderEnabled : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<bool>(
                name: "ReminderEnabled",
                table: "Therapies",
                type: "bit",
                nullable: false,
                defaultValue: false);

            migrationBuilder.AddColumn<DateTime>(
                name: "ReminderLastSentDate",
                table: "Therapies",
                type: "datetime2",
                nullable: true);

            migrationBuilder.Sql(
                "UPDATE Therapies SET ReminderEnabled = 1 " +
                "WHERE ReminderTime IS NOT NULL OR ReminderEmailEnabled = 1");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ReminderEnabled",
                table: "Therapies");

            migrationBuilder.DropColumn(
                name: "ReminderLastSentDate",
                table: "Therapies");
        }
    }
}
