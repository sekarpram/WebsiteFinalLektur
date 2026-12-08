import { createClient } from "@supabase/supabase-js";
import { units } from "../content";
import type { Answer } from "../content/types";
import { projectId, publicAnonKey } from "../../utils/supabase/info";

export type Monitor = { response: string; checks: string[]; notes: string };
export type StoredFeedback = {
  correct: boolean;
  points: number;
  key: string[];
  explanation: string;
};
export type Progress = {
  planning?: string[];
  monitoring: Monitor[];
  answers: Answer[];
  feedback: StoredFeedback[];
  essay?: string;
  score?: number;
  reflection?: Answer[];
  completedAt?: string;
};
export type Student = {
  id: string;
  name: string;
  school: string;
  classroom: string;
  units: Progress[];
  registeredAt: string;
  final?: Answer[];
};
export type StaffRole = "teacher" | "researcher";
export type Session =
  | { role: "teacher"; name: string; staffRole: StaffRole; school: string | null; rows: Student[] }
  | { role: "student"; student: Student };
export type Submission =
  | { type: "start" }
  | { type: "planning"; value: string[] }
  | { type: "monitor"; index: number; value: Monitor }
  | { type: "question"; index: number; value: Answer }
  | { type: "essay"; value: string }
  | { type: "reflection"; value: Answer[] };

const client = createClient(`https://${projectId}.supabase.co`, publicAnonKey, {
  auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: false },
});
const tokenKey = "lektur.supabase.session.v1";
let token = localStorage.getItem(tokenKey) || "";
const listeners = new Set<() => void>();
const normalizeProgress = (student: Student) => ({
  ...student,
  units: (student.units || []).map((unit) => ({
    ...unit,
    monitoring: unit.monitoring || [],
    answers: unit.answers || [],
    feedback: unit.feedback || [],
    planning: unit.planning || undefined,
    essay: unit.essay || undefined,
    score: unit.score ?? undefined,
    reflection: unit.reflection || undefined,
    completedAt: unit.completedAt || undefined,
  })),
  final: student.final || undefined,
});
function fail(error: { message: string; code?: string } | null) {
  if (!error) return;
  if (error.code === "P0001") throw new Error(error.message);
  if (["PGRST202", "PGRST205", "42P01"].includes(error.code || ""))
    throw new Error("Tabel Lektur belum diaktifkan di Supabase.");
  throw new Error("Penyimpanan Supabase tidak dapat diakses saat ini. Coba lagi.");
}
async function staffRows() {
  const response = await client.rpc("lektur_staff_students", { p_token: token });
  fail(response.error);
  return ((response.data || []) as Student[]).map(normalizeProgress);
}
async function completeSession(
  session: Omit<Extract<Session, { role: "teacher" }>, "rows"> | Session,
): Promise<Session> {
  if (session.role === "student")
    return { ...session, student: normalizeProgress(session.student) };
  return { ...session, rows: await staffRows() };
}
function saveToken(value: string) {
  token = value;
  localStorage.setItem(tokenKey, value);
}

export const schools = [
  "SMA Kartika XIX-2 Bandung",
  "SMAN 23 Bandung",
  "SMA Pasundan 2 Bandung",
] as const;
export const classrooms = ["XI-1", "XI-2", "XI-3", "XI-4", "XI-5", "XI-6"] as const;
export const completed = (student: Student) =>
  student.units.filter((unit) => unit?.completedAt).length;
export const isOpen = (student: Student, i: number) =>
  i === 0 || Boolean(student.units[i - 1]?.completedAt);
export const currentStage = (p: Progress | undefined, i: number) =>
  !p?.planning
    ? 0
    : p.monitoring.length < units[i].blocks.length
      ? 1
      : p.score === undefined
        ? 2
        : p.reflection
          ? 5
          : 4;
export const status = (student: Student, i: number) =>
  !isOpen(student, i)
    ? "Terkunci"
    : student.units[i]?.completedAt
      ? "Selesai"
      : student.units[i]
        ? "Sedang dikerjakan"
        : "Belum dimulai";

export const repository = {
  async loginStudent(school: string, classroom: string, name: string) {
    const response = await client.rpc("lektur_login_student", {
      p_school: school,
      p_classroom: classroom,
      p_name: name,
    });
    fail(response.error);
    const result = response.data as { token: string; session: Session };
    saveToken(result.token);
    return completeSession(result.session);
  },
  async loginStaff(code: string) {
    const response = await client.rpc("lektur_login_staff", { p_code: code });
    fail(response.error);
    const result = response.data as { token: string; session: Session };
    saveToken(result.token);
    return completeSession(result.session);
  },
  async restore() {
    if (!token) return null;
    const response = await client.rpc("lektur_restore", { p_token: token });
    if (response.error) {
      token = "";
      localStorage.removeItem(tokenKey);
      return null;
    }
    return completeSession(response.data as Session);
  },
  async refreshStaff() {
    return staffRows();
  },
  async logout() {
    if (token) await client.rpc("lektur_logout", { p_token: token });
    token = "";
    localStorage.removeItem(tokenKey);
    listeners.forEach((listener) => listener());
  },
  onSignedOut(callback: () => void) {
    listeners.add(callback);
    const storage = (event: StorageEvent) => {
      if (event.key === tokenKey && !event.newValue) {
        token = "";
        callback();
      }
    };
    addEventListener("storage", storage);
    return () => {
      listeners.delete(callback);
      removeEventListener("storage", storage);
    };
  },
  async saveUnit(index: number, action: Submission) {
    const response = await client.rpc("lektur_submit", {
      p_token: token,
      p_unit: index,
      p_kind: action.type,
      p_part: "index" in action ? action.index : null,
      p_value: "value" in action ? action.value : null,
    });
    fail(response.error);
    return normalizeProgress(response.data as Student);
  },
  async saveFinal(value: Answer[]) {
    const response = await client.rpc("lektur_submit", {
      p_token: token,
      p_unit: null,
      p_kind: "final",
      p_part: null,
      p_value: value,
    });
    fail(response.error);
    return normalizeProgress(response.data as Student);
  },
};
