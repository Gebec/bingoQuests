import type { Session } from "@supabase/supabase-js";
import { createContext, useContext, useEffect, useState } from "react";
import type { PropsWithChildren } from "react";

import { supabase } from "../lib/supabase";

type SessionContextValue = {
  session: Session | null;
  isRestoring: boolean;
};

const SessionContext = createContext<SessionContextValue | undefined>(
  undefined,
);

// Restores the persisted session before the first screen renders (the
// `isRestoring` flag covers that gap with a loading state) and re-evaluates
// on every auth state change, so the route guard in RootNavigator always
// sees an up-to-date session.
export function SessionProvider({ children }: PropsWithChildren) {
  const [session, setSession] = useState<Session | null>(null);
  const [isRestoring, setIsRestoring] = useState(true);

  useEffect(() => {
    supabase.auth.getSession().then(({ data }) => {
      setSession(data.session);
      setIsRestoring(false);
    });

    const { data: subscription } = supabase.auth.onAuthStateChange(
      (_event, nextSession) => {
        setSession(nextSession);
      },
    );

    return () => subscription.subscription.unsubscribe();
  }, []);

  return (
    <SessionContext.Provider value={{ session, isRestoring }}>
      {children}
    </SessionContext.Provider>
  );
}

export function useSession(): SessionContextValue {
  const context = useContext(SessionContext);

  if (!context) {
    throw new Error("useSession must be used within a SessionProvider");
  }

  return context;
}
