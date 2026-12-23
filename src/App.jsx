
import React, { useEffect, useState } from 'react';
import { supabase, supabaseReady } from './lib/supabase';

import {
  ShieldCheck,
  School,
  FolderLock,
  FileText,
  Download,
  LogOut,
  LockKeyhole,
  Cloud,
  BookOpen,
  Users,
  Clock3,
  AlertCircle
} from 'lucide-react';


function App() {
  const [session, setSession] = useState(null);
  const [profile, setProfile] = useState(null);
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState('');

  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [schoolId, setSchoolId] = useState('');

  const [mode, setMode] = useState('login');


  // -----------------------------------------
  // CHECK SUPABASE SESSION
  // -----------------------------------------

  useEffect(() => {
    if (!supabaseReady || !supabase) return;

    let active = true;

    supabase.auth.getSession().then(({ data, error }) => {
      if (!active) return;

      if (error) {
        setNotice(error.message);
        return;
      }

      setSession(data.session);
    });

    const {
      data: { subscription }
    } = supabase.auth.onAuthStateChange((_event, nextSession) => {
      if (active) {
        setSession(nextSession);
      }
    });

    return () => {
      active = false;
      subscription.unsubscribe();
    };
  }, []);


  // -----------------------------------------
  // LOAD USER PROFILE
  // -----------------------------------------

  useEffect(() => {
    if (!session || !supabase) {
      setProfile(null);
      return;
    }

    let active = true;

    async function loadProfile() {
      const { data, error } = await supabase
        .from('profiles')
        .select('id,email,display_name,platform_role')
        .eq('id', session.user.id)
        .maybeSingle();

      if (!active) return;

      if (error) {
        setNotice(`Profile loading error: ${error.message}`);
        setProfile(null);
        return;
      }

      setProfile(data);
    }

    loadProfile();

    return () => {
      active = false;
    };
  }, [session]);


  // -----------------------------------------
  // SIGN IN
  // -----------------------------------------

  async function signIn(e) {
    e.preventDefault();

    if (!supabase) {
      setNotice('Supabase is not configured.');
      return;
    }

    setBusy(true);
    setNotice('');

    try {
      const { error } = await supabase.auth.signInWithPassword({
        email: email.trim(),
        password
      });

      if (error) {
        setNotice(error.message);
      }

    } catch (error) {
      setNotice(error.message || 'Unable to sign in. Please try again.');

    } finally {
      setBusy(false);
    }
  }


  // -----------------------------------------
  // TEACHER REGISTRATION
  // -----------------------------------------

  async function signUpTeacher(e) {
    e.preventDefault();

    if (!supabase) {
      setNotice('Supabase is not configured.');
      return;
    }

    if (!email.trim() || !password || !schoolId.trim()) {
      setNotice('Please complete all registration fields.');
      return;
    }

    if (password.length < 8) {
      setNotice('Your password must contain at least 8 characters.');
      return;
    }

    setBusy(true);
    setNotice('');

    try {
      const { data, error } = await supabase.auth.signUp({
        email: email.trim(),
        password,

        options: {
          data: {
            school_code: schoolId.trim().toUpperCase(),
            requested_role: 'teacher'
          }
        }
      });

      if (error) {
        setNotice(error.message);
      } else if (data.session) {
        setNotice(
          'Account created. Your school membership must be approved by its administrator.'
        );
      } else {
        setNotice(
          'Account request created. Check your email to confirm your account, then wait for your school administrator to approve access.'
        );
      }

    } catch (error) {
      setNotice(
        error.message || 'Registration failed. Please try again.'
      );

    } finally {
      setBusy(false);
    }
  }


  // -----------------------------------------
  // SIGN OUT
  // -----------------------------------------

  async function signOut() {
    if (!supabase) return;

    setBusy(true);

    try {
      const { error } = await supabase.auth.signOut();

      if (error) {
        setNotice(error.message);
        return;
      }

      setProfile(null);
      setNotice('');

    } catch (error) {
      setNotice(error.message || 'Unable to sign out.');

    } finally {
      setBusy(false);
    }
  }


  // -----------------------------------------
  // SCREEN SELECTION
  // -----------------------------------------

  if (!supabaseReady) {
    return <SetupScreen />;
  }

  if (!session) {
    return (
      <AuthScreen
        mode={mode}
        setMode={setMode}

        email={email}
        setEmail={setEmail}

        password={password}
        setPassword={setPassword}

        schoolId={schoolId}
        setSchoolId={setSchoolId}

        busy={busy}
        notice={notice}
        setNotice={setNotice}

        signIn={signIn}
        signUpTeacher={signUpTeacher}
      />
    );
  }

  return (
    <Dashboard
      session={session}
      profile={profile}
      notice={notice}
      onSignOut={signOut}
    />
  );
}


// =========================================
// SUPABASE SETUP SCREEN
// =========================================

function SetupScreen() {
  return (
    <div className="center">
      <div className="panel setup">

        <div className="brand">
          <div className="logo">
            <Cloud />
          </div>

          <div>
            <b>JOAT-ReportPro</b>
            <small>Online Master App</small>
          </div>
        </div>

        <h1>Connect your Supabase project</h1>

        <p>
          Add your project URL and publishable/anon key
          to the .env file.
          Never use a service-role key in this browser app.
        </p>

        <div className="hint">
          <AlertCircle size={18} />

          This is the expected setup screen until
          the Supabase credentials are configured.
        </div>

      </div>
    </div>
  );
}


// =========================================
// AUTHENTICATION SCREEN
// =========================================

function AuthScreen(p) {
  const isLogin = p.mode === 'login';

  function switchMode() {
    p.setNotice('');
    p.setMode(isLogin ? 'register' : 'login');
  }

  return (
    <div className="auth-layout">

      {/* LEFT HERO SECTION */}

      <section className="hero">

        <div className="brand light">
          <div className="logo">
            <Cloud />
          </div>

          <div>
            <b>JOAT-ReportPro</b>
            <small>Online Master App</small>
          </div>
        </div>

        <div className="hero-copy">

          <span className="eyebrow">
            SCHOOL DOCUMENT WORKSPACE
          </span>

          <h1>
            One secure online workspace for your school.
          </h1>

          <p>
            Access school folders, work on authorised
            documents and save your progress online.
          </p>

          <div className="hero-points">

            <span>
              <ShieldCheck />
              School-level protection
            </span>

            <span>
              <FolderLock />
              Password-protected folders
            </span>

            <span>
              <Clock3 />
              30-day working-file retention
            </span>

          </div>
        </div>

        <small className="copyright">
          © JOAT Technologies
        </small>

      </section>


      {/* RIGHT AUTHENTICATION SECTION */}

      <main className="auth-main">

        <div className="auth-card">

          <div className="mobile-brand brand">

            <div className="logo">
              <Cloud />
            </div>

            <div>
              <b>JOAT-ReportPro</b>
              <small>Online Master App</small>
            </div>

          </div>


          <span className="eyebrow">
            WELCOME
          </span>


          <h2>
            {isLogin
              ? 'Sign in to your school'
              : 'Create teacher account'}
          </h2>


          <p className="muted">
            {isLogin
              ? 'Use your registered email and password.'
              : 'Register with the School ID provided by your headteacher.'}
          </p>


          {/* AUTHENTICATION FORM */}

          <form onSubmit={isLogin ? p.signIn : p.signUpTeacher}>

            <label>
              Email address

              <input
                type="email"
                value={p.email}
                onChange={e => p.setEmail(e.target.value)}
                required
                autoComplete="email"
                placeholder="name@school.edu"
              />

            </label>


            <label>
              Password

              <input
                type="password"
                value={p.password}
                onChange={e => p.setPassword(e.target.value)}
                required
                minLength={8}
                autoComplete={
                  isLogin
                    ? 'current-password'
                    : 'new-password'
                }
                placeholder="At least 8 characters"
              />

            </label>


            {/* SCHOOL ID - REGISTRATION ONLY */}

            {!isLogin && (

              <label>
                School ID

                <input
                  type="text"
                  value={p.schoolId}
                  onChange={e => p.setSchoolId(e.target.value)}
                  required
                  placeholder="Enter ID supplied by headteacher"
                  autoCapitalize="characters"
                />

              </label>

            )}


            <button
              type="submit"
              className="primary"
              disabled={p.busy}
            >

              {p.busy
                ? 'Please wait…'
                : isLogin
                  ? 'Sign in'
                  : 'Create teacher account'}

            </button>

          </form>


          {/* NOTIFICATION */}

          {p.notice && (

            <div
              className="notice"
              role="status"
              aria-live="polite"
            >
              {p.notice}
            </div>

          )}


          {/* SWITCH LOGIN / REGISTRATION */}

          <div className="switch">

            {isLogin
              ? 'New teacher?'
              : 'Already registered?'}

            {' '}

            <button
              type="button"
              className="link"
              onClick={switchMode}
            >

              {isLogin
                ? 'Create an account'
                : 'Sign in'}

            </button>

          </div>


          <p className="security">
            <LockKeyhole size={14} />

            Access is subject to your school's
            approval and folder permissions.
          </p>

        </div>

      </main>

    </div>
  );
}


// =========================================
// MAIN DASHBOARD
// =========================================

function Dashboard({ session, profile, notice, onSignOut }) {

  const name =
    profile?.display_name || session.user.email;

  const role =
    profile?.platform_role || 'school_user';

  return (

    <div className="app-shell">


      {/* SIDEBAR */}

      <aside className="sidebar">

        <div className="brand light">

          <div className="logo">
            <Cloud />
          </div>

          <div>
            <b>JOAT-ReportPro</b>
            <small>Online Master App</small>
          </div>

        </div>


        <div className="side-label">
          WORKSPACE
        </div>


        <div className="nav active">
          <BookOpen />
          Overview
        </div>


        <div className="nav">
          <FolderLock />
          My folders
        </div>


        <div className="nav">
          <FileText />
          My documents
        </div>


        {role === 'owner' && (

          <div className="nav">
            <ShieldCheck />
            Platform control
          </div>

        )}


        {role === 'school_admin' && (

          <>
            <div className="nav">
              <Users />
              Teachers
            </div>

            <div className="nav">
              <FolderLock />
              Folder management
            </div>
          </>

        )}


        {/* USER INFORMATION */}

        <div className="side-bottom">

          <div className="user-chip">

            <div className="avatar">
              {String(name).slice(0, 1).toUpperCase()}
            </div>

            <div>
              <b>{name}</b>

              <small>
                {role.replace('_', ' ')}
              </small>
            </div>

          </div>


          <button
            type="button"
            className="logout"
            onClick={onSignOut}
          >

            <LogOut size={16} />
            Sign out

          </button>

        </div>

      </aside>


      {/* DASHBOARD CONTENT */}

      <main className="main">

        <header className="topbar">

          <div>

            <span className="eyebrow">
              ONLINE WORKSPACE
            </span>

            <h1>
              Welcome back
            </h1>

          </div>


          <span className="status">
            <i />
            Connected
          </span>

        </header>


        {notice && (
          <div className="notice">
            {notice}
          </div>
        )}


        {/* WELCOME CARD */}

        <div className="welcome-card">

          <div>

            <span className="eyebrow">
              YOUR WORKSPACE
            </span>

            <h2>
              School documents, in one place.
            </h2>

            <p>
              Your school folders and permitted
              documents will appear here once
              your school membership is active.
            </p>

          </div>


          <div className="welcome-icon">
            <School size={42} />
          </div>

        </div>


        {/* QUICK ACCESS */}

        <div className="section-head">

          <div>

            <h2>
              Quick access
            </h2>

            <p className="muted">
              Your available workspace tools
            </p>

          </div>

        </div>


        <div className="tiles">


          <div className="tile">

            <FolderLock />

            <b>
              Protected folders
            </b>

            <p>
              Open folders using the password
              supplied by your headteacher.
            </p>

          </div>


          <div className="tile">

            <FileText />

            <b>
              My documents
            </b>

            <p>
              Continue working on documents
              you have saved online.
            </p>

          </div>


          <div className="tile">

            <Download />

            <b>
              Downloads
            </b>

            <p>
              Download documents you are
              authorised to access.
            </p>

          </div>


        </div>


        {/* RETENTION NOTICE */}

        <div className="notice info">

          <Clock3 size={17} />

          Teacher working copies are retained
          for a maximum of 30 days.

        </div>

      </main>

    </div>

  );
}


export default App;
