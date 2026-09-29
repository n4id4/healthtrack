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
        void AddDiagnosis(string patientId, DiagnosisInsertRequest request);
        List<DiagnosisModel> GetDiagnoses(string patientId);
        void AddTherapy(string patientId, TherapyInsertRequest request);
        List<TherapyModel> GetTherapies(string patientId);
        List<AppointmentModel> GetAppointments(string patientId);
        void AddAppointment(string patientId, string doctorId, AppointmentInsertRequest request);
        List<DateTime> GetAvailableAppointmentSlots(string patientId, string doctorId, DateTime date);
        List<AppointmentModel> GetDoctorAppointments(string doctorId, DateTime from, DateTime to);
    }
}
