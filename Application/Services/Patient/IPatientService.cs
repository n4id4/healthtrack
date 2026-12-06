using Application.DTOs;
using Application.DTOs.Models;
using Application.SearchObjects;
using Application.Services.Base;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;

namespace Application.Services.Patient
{
    public interface IPatientService : ICRUDService<PatientModel, PatientSearchObject, PatientInsertRequest, PatientUpdateRequest, string>
    {
        PatientModel? GetPatientProfile(string patientId);
        DoctorProfileModel? GetDoctorProfile(string doctorId);
        DoctorProfileModel UpdateDoctorProfile(string doctorId, DoctorProfileUpdateRequest request);
        void AddDiagnosis(string patientId, DiagnosisInsertRequest request);
        List<DiagnosisModel> GetDiagnoses(string patientId);
        void SetDiagnosisActive(string patientId, int diagnosisId, bool isActive);
        void AddTherapy(string patientId, TherapyInsertRequest request);
        List<TherapyModel> GetTherapies(string patientId);
        List<AppointmentModel> GetAppointments(string patientId);
        void AddAppointment(string patientId, string doctorId, AppointmentInsertRequest request);
        List<DateTime> GetAvailableAppointmentSlots(string patientId, string doctorId, DateTime date);
        List<AppointmentModel> GetDoctorAppointments(string doctorId, DateTime from, DateTime to);
        List<DoctorLookupModel> GetDoctorsForAppointments();
        List<DateTime> GetAvailableAppointmentSlotsForDoctor(string doctorId, DateTime date);
        void CancelDoctorAppointment(string doctorId, int appointmentId);
        void CancelMyAppointment(string patientId, int appointmentId);
        List<NotificationModel> GetDoctorNotifications(string doctorId, int take = 10);
        void MarkDoctorNotificationAsRead(string doctorId, int notificationId);
        List<NotificationModel> GetPatientNotifications(string patientId, int take = 50);
        void MarkPatientNotificationAsRead(string patientId, int notificationId);
        void DeletePatientNotification(string patientId, int notificationId);
        List<PatientParameterReadingModel> GetLatestParameterReadings(string patientId);
        List<PatientParameterReadingModel> GetParameterReadings(string patientId, string parameterKey, int days);
        void AddParameterReading(string patientId, string parameterKey, ParameterReadingInsertRequest request);
        TherapyModel UpdateTherapy(string patientId, int therapyId, TherapyUpdateRequest request);
        void DeleteTherapy(string patientId, int therapyId);
        List<PatientTherapyModel> GetMyTherapies(string patientId);
        void MarkTherapyTaken(string patientId, int therapyId, TherapyTakenRequest request);
        void UpdateMyTherapyReminder(string patientId, int therapyId, TherapyReminderRequest request);
        List<JournalEntryModel> GetJournalEntries(string userId, DateTime date, bool isDoctor = false);
        JournalEntryModel AddJournalEntry(string userId, JournalEntryInsertRequest request, bool isDoctor = false);
        void DeleteJournalEntry(string userId, int entryId, bool isDoctor = false);
    }
}
