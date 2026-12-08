import { useEffect, useRef, useState, type MouseEvent } from 'react'
import { Brand, Icon } from './ui'
import { repository, type Session, type Student } from './lib/repository'
import { Landing } from './pages/Landing'
import { Completion, Guide, Login, StudentDashboard } from './pages/Student'
import { Learning, stageSlugs } from './pages/Learning'
import { TeacherDashboard } from './pages/Teacher'

const getRoute = () => location.hash || '#/'
const leaveMessage = 'Ada jawaban yang belum disimpan. Tinggalkan halaman ini?'
function Header({ session, name, section, logout }: { session: Session | null; name?: string; section: boolean; logout: () => void }) {
  const [expanded, setExpanded] = useState(false)
  const student = session?.role === 'student', teacher = session?.role === 'teacher'
  const links = section ? [{ href: '#metode', label: 'Strategi PME' }, { href: '#unit', label: 'Unit Pembelajaran' }, { href: '#tentang', label: 'Tentang' }] :
    [{ href: student ? '#/belajar' : teacher ? '#/guru/dashboard' : '#/', label: student ? 'Beranda Belajar' : teacher ? 'Dashboard Guru' : 'Beranda' }, { href: '#/panduan', label: 'Panduan' }]
  return <header className="relative z-10 border-b border-line bg-white"><div className="wrap grid min-h-[74px] grid-cols-[auto_1fr_auto] items-center gap-2 lg:gap-8">
    <Brand/><nav className={`${expanded ? 'flex' : 'hidden'} absolute top-full right-0 left-0 flex-col gap-1 border-b border-line bg-white px-5 py-4 shadow-sm md:static md:flex md:flex-row md:items-center md:justify-center md:gap-3 md:border-0 md:p-0 md:shadow-none lg:gap-6`} id="main-nav" aria-label="Navigasi utama">
      {links.map(link => <a href={link.href} key={link.href} onClick={() => setExpanded(false)} className="flex min-h-11 items-center rounded-md px-2 text-sm font-semibold text-[#40516a] hover:text-denim">{link.label}</a>)}
      {!session && <a href="#/guru" onClick={() => setExpanded(false)} className="btn btn-outline justify-start md:hidden"><Icon name="user" size={17}/> Masuk Guru</a>}
    </nav><div className="col-start-3 flex items-center gap-2">{!session ? <><a href="#/guru" className="btn btn-outline hidden md:inline-flex">Masuk Guru</a><a href="#/masuk" className="btn btn-primary whitespace-nowrap">Masuk Siswa</a></> : <>
      <span className="hidden max-w-36 truncate text-sm font-semibold text-denim lg:block" title={name}>{name}</span><button className="btn btn-outline" onClick={logout}>Keluar</button></>}
      <button className="icon-btn md:hidden" onClick={() => setExpanded(!expanded)} aria-label={expanded ? 'Tutup menu' : 'Buka menu'} aria-expanded={expanded} aria-controls="main-nav"><Icon name={expanded ? 'close' : 'menu'}/></button></div>
  </div></header>
}

export default function App() {
  const [route, setRoute] = useState(getRoute)
  const [session, setSession] = useState<Session | null>(null)
  const [restoring, setRestoring] = useState(true)
  const [error, setError] = useState('')
  const [saving, setSaving] = useState(false)
  const page = useRef<HTMLElement>(null), current = useRef(route), dirty = useRef(false), pending = useRef(false), first = useRef(true)
  const student = session?.role === 'student' ? session.student : undefined
  const landing = route === '#/' || ['#metode', '#unit', '#tentang'].includes(route)
  const change = (next: string) => { if (next !== current.current) { current.current = next; dirty.current = false; setError(''); setRoute(next) } }
  const go = (next: string) => { if (next !== current.current) { history.pushState(null, '', next); change(next) } }

  useEffect(() => {
    let active = true
    repository.restore().then(value => { if (active) setSession(value) }).catch(err => { if (active) setError(err instanceof Error ? err.message : 'Sesi tidak dapat dimuat.') }).finally(() => { if (active) setRestoring(false) })
    const off = repository.onSignedOut(() => setSession(null))
    return () => { active = false; off() }
  }, [])
  useEffect(() => {
    if (session?.role !== 'teacher') return
    const timer = window.setInterval(() => {
      if (pending.current || document.visibilityState !== 'visible') return
      repository.refreshStaff().then(rows => setSession(old => old?.role === 'teacher' ? { ...old, rows } : old)).catch(() => {})
    }, 15_000)
    return () => clearInterval(timer)
  }, [session?.role])
  useEffect(() => {
    const handle = () => { const next = getRoute(); if (next !== current.current && (pending.current || (dirty.current && !confirm(leaveMessage)))) history.replaceState(null, '', current.current); else change(next) }
    const unload = (event: BeforeUnloadEvent) => { if (dirty.current || pending.current) { event.preventDefault(); event.returnValue = '' } }
    addEventListener('hashchange', handle); addEventListener('beforeunload', unload)
    return () => { removeEventListener('hashchange', handle); removeEventListener('beforeunload', unload) }
  }, [])
  useEffect(() => {
    if (landing && route !== '#/') document.getElementById(route.slice(1))?.scrollIntoView({ block: 'start' })
    else if (!first.current) { page.current?.focus({ preventScroll: true }); scrollTo(0, 0) }
    first.current = false
  }, [route, landing])
  function follow(e: MouseEvent<HTMLDivElement>) {
    if (e.defaultPrevented || e.button || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || !(e.target instanceof Element)) return
    const to = e.target.closest('a')?.getAttribute('href')
    if (!to?.startsWith('#')) return
    e.preventDefault()
    if (to === current.current) to.startsWith('#/') ? scrollTo(0, 0) : document.getElementById(to.slice(1))?.scrollIntoView()
    else if (!pending.current && (!dirty.current || confirm(leaveMessage))) go(to)
  }
  function enter(value: Session) { setSession(value); go(value.role === 'student' ? '#/belajar' : '#/guru/dashboard') }
  async function logout() {
    if (pending.current || (dirty.current && !confirm(leaveMessage))) return
    pending.current = true
    try { await repository.logout(); setSession(null); go('#/') } catch (err) { setError(err instanceof Error ? err.message : 'Tidak dapat keluar.') } finally { pending.current = false }
  }
  async function attempt(save: () => Promise<Student>, next?: string) {
    if (pending.current) return
    pending.current = true; setSaving(true); setError('')
    try { const updated = await save(); setSession({ role: 'student', student: updated }); dirty.current = false; if (next) go(next) }
    catch (err) { setError(err instanceof Error ? err.message : 'Jawaban tidak tersimpan. Coba lagi.'); scrollTo(0, 0) }
    finally { pending.current = false; setSaving(false) }
  }
  let content
  if (landing) content = <Landing student={Boolean(student)} teacher={session?.role === 'teacher'}/>
  else if (route === '#/panduan') content = <Guide student={Boolean(student)}/>
  else if (restoring) content = <div className="wrap py-10" role="status">Memuat sesi dan progres…</div>
  else if (route === '#/guru' || route === '#/guru/dashboard') content = session?.role === 'teacher' ? <TeacherDashboard rows={session.rows} schoolScope={session.school} role={session.staffRole}/> : <Login key="teacher-login" teacher enter={enter}/>
  else if (route === '#/belajar' || route === '#/masuk' || route === '#/penyelesaian' || route.startsWith('#/unit/')) {
    if (!student) content = <Login key="student-login" teacher={false} enter={enter}/>
    else if (route === '#/penyelesaian') content = <Completion student={student} dirty={() => { dirty.current = true }} save={value => attempt(() => repository.saveFinal(value))}/>
    else if (route.startsWith('#/unit/')) {
      const [, , unit, slug, part] = route.split('/'), index = Number(unit) - 1
      content = <Learning key={route} student={student} index={index} stage={slug ? (stageSlugs.includes(slug) ? stageSlugs.indexOf(slug) : -2) : -1} segment={part ? Number(part) - 1 : undefined} actions={{ dirty: () => { dirty.current = true }, save: (action, next) => attempt(() => repository.saveUnit(index, action), next) }}/>
    } else content = <StudentDashboard student={student}/>
  } else content = <div className="wrap py-14"><h1 className="section-title">Halaman tidak ditemukan</h1><a href="#/" className="btn btn-primary mt-4">Ke beranda</a></div>
  const name = student?.name || (session?.role === 'teacher' ? session.name : '')
  return <div className="min-h-screen" onClick={follow}><Header key={landing ? 'landing' : route} session={session} name={name} section={landing} logout={logout}/>
    <main id="konten" tabIndex={-1} ref={page} className="outline-none">{error && <div className="wrap py-2"><p className="rounded-lg bg-[#fff1ef] p-3 text-sm font-semibold text-[#822f2b]" role="alert">{error}</p></div>}
      {saving && <div className="wrap py-2" role="status">Menyimpan ke Supabase…</div>}<div inert={saving}>{content}</div></main></div>
}
