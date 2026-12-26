CREATE OR REPLACE FUNCTION public.record_game_session(p_game_type text, p_difficulty integer, p_score integer, p_accuracy numeric, p_raw_accuracy numeric, p_max_level integer, p_duration_seconds integer, p_next_level integer, p_completed boolean DEFAULT true, p_mean_response_time_ms integer DEFAULT NULL::integer, p_mood smallint DEFAULT NULL::smallint, p_sleep_quality smallint DEFAULT NULL::smallint, p_meds_taken boolean DEFAULT NULL::boolean, p_context_factor real DEFAULT NULL::real)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
declare
  v_now timestamptz := now();
begin
  insert into public.game_sessions
    (patient_id, game_type, difficulty, score, accuracy, raw_accuracy,
     max_level, duration_seconds, completed, mean_response_time_ms,
     mood, sleep_quality, meds_taken, context_factor, played_at, created_at)
  values
    (auth.uid(), p_game_type, p_difficulty, p_score, p_accuracy, p_raw_accuracy,
     p_max_level, p_duration_seconds, p_completed, p_mean_response_time_ms,
     p_mood, p_sleep_quality, p_meds_taken, p_context_factor, v_now, v_now);

  insert into public.adaptive_levels
    (patient_id, game_type, current_level, last_score, last_accuracy, updated_at)
  values
    (auth.uid(), p_game_type, p_next_level, p_score, p_accuracy, v_now)
  on conflict (patient_id, game_type)
  do update set
    current_level  = excluded.current_level,
    last_score     = excluded.last_score,
    last_accuracy  = excluded.last_accuracy,
    updated_at     = excluded.updated_at;

  insert into public.game_performance
    (patient_id, game_type, average_score, average_accuracy,
     current_level, total_sessions, updated_at)
  select
    auth.uid(), p_game_type,
    round(avg(score)::numeric, 2),
    round(avg(accuracy)::numeric, 2),
    p_next_level,
    count(*),
    v_now
  from public.game_sessions
  where patient_id = auth.uid()
    and game_type = p_game_type
  on conflict (patient_id, game_type) do update set
    average_score    = excluded.average_score,
    average_accuracy = excluded.average_accuracy,
    current_level    = excluded.current_level,
    total_sessions   = excluded.total_sessions,
    updated_at       = excluded.updated_at;
end;
$function$
