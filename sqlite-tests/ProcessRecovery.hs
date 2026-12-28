module ProcessRecovery (child, checks, memoryFactory) where

import Control.Exception (bracket)
import Control.Monad (unless, when)
import Data.List (sort)
import qualified Synaphe as S
import Synaphe.Storage
import Synaphe.Storage.Backend (Backend(..))
import qualified Synaphe.Storage.Conformance as C
import qualified Synaphe.Storage.Memory as M
import Synaphe.Storage.Program
import Synaphe.Storage.SQLite
import Synaphe.Storage.SQLite.Testing
import System.Directory (doesFileExist, removeFile)
import System.Environment (getExecutablePath)
import System.Exit (ExitCode(..))
import System.IO (hClose, hFlush, hGetLine, hPutStrLn, stdout)
import System.Posix.Signals (raiseSignal, sigKILL)
import System.Process

memoryFactory :: C.Factory
memoryFactory a e ps use = M.newMemory a e ps >>= use . driver
  where
    driver m = C.Driver (M.storage m) (M.advanceTo m) (M.submitWith m . cut) $ do
      Right bytes <- M.freeze m
      Right other <- M.reopen a e ps bytes
      pure (driver other)
    cut C.BeforeCommit = M.LoseBefore
    cut C.AfterCommit = M.LoseAfter

-- The receiver cannot deduplicate. An uncertain dispatch requires inquiry.
single :: Spec Integer () Bool () String ()
single = C.fixture
  { workflow = (workflow C.fixture)
      { S.definition = S.Definition "single-review" 1
      , S.initialise = \_ _ -> Right (S.Await () [S.send task policy ()])
      , S.capabilities = const policy }
  , identify = \i -> let Start k _ body owners = identify C.fixture i
                      in Start k (formatOf single) body owners }
  where policy = S.Policy S.MustResolve S.NoRepeat

task :: S.Label
task = S.Label "task"

backend :: Backend
backend = Backend authority epoch [Program single]

authority :: Authority
authority = Authority "process-test"

epoch :: Epoch
epoch = Epoch 1

request :: String -> Command a -> Request a
request = Request authority epoch . OpId

beginRun :: Request StartResult
beginRun = request "start" (StartOrLoad (identify single 10))

child :: String -> FilePath -> IO ()
child mode file = do
  Right db <- reopen file backend Manual
  let port = storage db
      killAt boundary current = when (boundary == current) (raiseSignal sigKILL)
      cut boundary = submitWith db (killAt boundary) beginRun >> fail "missed commit boundary"
  case mode of
    "before" -> cut BeforeSQLCommit
    "after" -> cut AfterSQLCommit
    "effect" -> do
      Right (Found (Created rid)) <- observe port (Outcome beginRun)
      Right (Found (LeaseAttempt attempt)) <- observe port (NextWork rid)
      Applied (Right grant) <- submit port (request "lease" (Acquire rid attempt (Worker "A") (Duration 1)))
      _ <- dispatchOnce port authority epoch (OpId "begin") (OpId "finish") grant $ \info -> do
        appendFile (file ++ ".receiver") (show (dispatchKey info) ++ "\n")
        raiseSignal sigKILL
        fail "survived interruption"
      fail "effect was never called"
    name | name == "Alice" || name == "Bob" -> do
      Right (Found (Created rid)) <- observe port (Outcome beginRun)
      Right (Found (ClaimEffect rev label)) <- observe port (NextWork rid)
      putStrLn "ready"
      hFlush stdout
      "go" <- getLine
      let claim = request name (Local rid rev (Claim label))
      result <- submit port claim
      case result of
        Applied answer -> do
          Replayed same <- submit port claim
          unless (same == answer) (fail "receipt changed")
          case answer of
            Saved (Accepted _) -> putStrLn "won"
            Stale -> putStrLn "stale"
            other -> fail (show other)
        _ -> fail "expected fresh race receipt"
    _ -> fail "unknown subprocess mode"

checks :: FilePath -> IO ()
checks file = do
  exe <- getExecutablePath
  Right _ <- initialize file backend Manual
  let open = reopen file backend Manual >>= either (fail . show) (pure . storage)
      kill mode = do
        (_,_,_,p) <- createProcess (proc exe ["child",mode,file])
        exit <- waitForProcess p
        unless (exit == ExitFailure (negate (fromIntegral sigKILL))) (fail (show (mode,exit)))
      launch name = do
        (Just input,Just output,_,process) <- createProcess
          (proc exe ["child",name,file]) {std_in=CreatePipe,std_out=CreatePipe}
        pure (input,output,process)
      reap (_,_,p) = terminateProcess p >> waitForProcess p >> pure ()
  kill "before"
  old <- open
  Right NotObserved <- observe old (Outcome beginRun)
  Right NotObserved <- observe old (Business (identify single 10))
  kill "after"
  db <- open
  Right (Found (Created rid)) <- observe db (Outcome beginRun)
  Right (Found sameRun) <- observe db (Business (identify single 10))
  Replayed (Created again) <- submit db beginRun
  unless (rid == sameRun && rid == again) (fail "partial start after commit")
  bracket (launch "Alice") reap $ \(ai,ao,a) ->
    bracket (launch "Bob") reap $ \(bi,bo,b) -> do
      mapM_ (\h -> hGetLine h >>= \s -> unless (s == "ready") (fail s)) [ao,bo]
      mapM_ (\h -> hPutStrLn h "go" >> hClose h) [ai,bi]
      answers <- mapM hGetLine [ao,bo]
      mapM_ hClose [ao,bo]
      codes <- mapM waitForProcess [a,b]
      unless (sort answers == ["stale","won"] && all (==ExitSuccess) codes) (fail (show answers))
  let evidence = file ++ ".receiver"
  bracket (pure evidence) (\p -> doesFileExist p >>= flip when (removeFile p)) $ \p -> do
    Right (Found (LeaseAttempt pending)) <- observe db (NextWork rid)
    kill "effect"
    Right fresh <- reopen file backend Manual
    let restored = storage fresh
    Right (Found (Right grant)) <- observe restored
      (Outcome (request "lease" (Acquire rid pending (Worker "A") (Duration 1))))
    NoSend (Replayed (Right _)) <- dispatchOnce restored authority epoch (OpId "begin") (OpId "finish")
      grant (const (fail "historical Begin authorized delivery"))
    Right () <- advanceTo fresh 1
    Right (Found (CheckReceiver attempt)) <- observe restored (NextWork rid)
    Applied (Left NeedsReview) <- submit restored (request "takeover" (Acquire rid attempt (Worker "B") (Duration 1)))
    Right NotObserved <- observe restored (Outcome (request "finish" (Finish grant Delivered)))
    receipt <- readFile p
    unless (lines receipt == [show (OperationKey authority rid task)]) (fail "receiver evidence changed")
  putStrLn "Process recovery passed pre/post-commit kills, competing resumes and effect-before-ack kill."
