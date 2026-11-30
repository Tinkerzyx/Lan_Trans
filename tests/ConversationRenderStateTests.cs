using System;
using LanTrans;

internal static class ConversationRenderStateTests {
    private static int cases;
    private static int failures;

    private static void Assert(bool condition, string message) {
        if (!condition) throw new Exception(message);
    }

    private static void Check(string name, Action test) {
        cases++;
        try { test(); Console.WriteLine("PASS " + name); }
        catch (Exception error) {
            failures++;
            Console.WriteLine("FAIL " + name + ": " + error.GetType().Name + " - " + error.Message);
        }
    }

    private static void ExpectSameException(Action action, Exception expected) {
        try { action(); }
        catch (Exception error) {
            Assert(Object.ReferenceEquals(error, expected), "render exception was replaced");
            return;
        }
        throw new Exception("render exception was swallowed");
    }

    private static int Main() {
        Check("success invalidates before rendering and commits after finishing", delegate {
            string key = "old";
            bool finished = false;
            ConversationRenderState.Update(ref key, "new", delegate {
                Assert(key == null, "old cache still valid inside render");
                finished = true;
            });
            Assert(finished && key == "new", "successful render was not committed");
        });
        Check("identical completed content skips rendering", delegate {
            string key = null;
            int draws = 0;
            ConversationRenderState.Update(ref key, "A", delegate { draws++; });
            ConversationRenderState.Update(ref key, "A", delegate { draws++; });
            Assert(draws == 1 && key == "A", "completed content was rendered twice");
        });
        Check("failure while clearing invalidates cache and propagates exception", delegate {
            string key = "A";
            string panel = "A";
            var error = new InvalidOperationException("synthetic clear failure");
            ExpectSameException(delegate {
                ConversationRenderState.Update(ref key, "B", delegate {
                    Assert(key == null, "cache was not invalidated before clearing");
                    panel = "";
                    throw error;
                });
            }, error);
            Assert(key == null && panel == "", "failed clear retained a completed key");
        });
        Check("partial item rendering leaves no completed key", delegate {
            string key = "A";
            string panel = "A";
            var error = new FormatException("synthetic item failure");
            ExpectSameException(delegate {
                ConversationRenderState.Update(ref key, "B", delegate {
                    panel = "B first item";
                    throw error;
                });
            }, error);
            Assert(key == null && panel == "B first item", "partial panel was marked complete");
        });
        Check("same content retries after failure", delegate {
            string key = null;
            int attempts = 0;
            var error = new InvalidOperationException("synthetic first attempt");
            ExpectSameException(delegate {
                ConversationRenderState.Update(ref key, "B", delegate { attempts++; throw error; });
            }, error);
            ConversationRenderState.Update(ref key, "B", delegate { attempts++; });
            Assert(attempts == 2 && key == "B", "same failed content did not retry");
        });
        Check("old successful content redraws after a different content failure", delegate {
            string key = null;
            string panel = "";
            int attempts = 0;
            ConversationRenderState.Update(ref key, "A", delegate { attempts++; panel = "A"; });
            var error = new InvalidOperationException("synthetic B failure");
            ExpectSameException(delegate {
                ConversationRenderState.Update(ref key, "B", delegate { attempts++; panel = "partial B"; throw error; });
            }, error);
            ConversationRenderState.Update(ref key, "A", delegate { attempts++; panel = "A"; });
            Assert(attempts == 3 && key == "A" && panel == "A", "old key suppressed panel recovery");
        });
        Check("finishing failure prevents commit and allows retry", delegate {
            string key = "A";
            string panel = "A";
            int attempts = 0;
            var error = new InvalidOperationException("synthetic finishing failure");
            ExpectSameException(delegate {
                ConversationRenderState.Update(ref key, "B", delegate { attempts++; panel = "B"; throw error; });
            }, error);
            Assert(key == null && panel == "B", "key committed before finishing succeeded");
            ConversationRenderState.Update(ref key, "B", delegate { attempts++; panel = "B finished"; });
            Assert(attempts == 2 && key == "B" && panel == "B finished", "finishing failure could not retry");
        });
        Check("explicit null and empty invalidation force redraw", delegate {
            string key = null;
            int attempts = 0;
            ConversationRenderState.Update(ref key, "A", delegate { attempts++; });
            key = null;
            ConversationRenderState.Update(ref key, "A", delegate { attempts++; });
            key = "";
            ConversationRenderState.Update(ref key, "A", delegate { attempts++; });
            Assert(attempts == 3 && key == "A", "explicit invalidation was ignored");
        });
        Check("different successful content replaces completed key", delegate {
            string key = "A";
            int attempts = 0;
            ConversationRenderState.Update(ref key, "B", delegate { attempts++; });
            ConversationRenderState.Update(ref key, "B", delegate { attempts++; });
            Assert(attempts == 1 && key == "B", "new completed content was not cached");
        });
        Console.WriteLine("ConversationRenderState: " + (cases - failures) + "/" + cases + " passed");
        return failures == 0 ? 0 : 1;
    }
}
