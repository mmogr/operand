import ExpressionCore
import TestSupport

/// A system as it is typed, and the letters that a person who types it wants found.
struct SystemToSolve: Sendable {
    /// Its rows, in the notation of `TreeNotation`, split by `;`.
    let rows: String
    /// The names a line above gives a value.
    var above = ""
    let wanted: String
    /// What the rule gives in place of that, where it is not what is wanted.
    var ruleGives: String?

    var system: Structure { get throws { try TreeNotation.tree("@sys(\(rows))").read() } }

    static func names(_ letters: String) -> [Name] { letters.split(separator: " ").compactMap { Name(String($0)) } }

    /// Sixty, each with what is wanted written down before there was a rule: from school
    /// algebra, geometry, money and physics. A rule that misses one is no reason to change
    /// what is wanted: it is to say what it gives there (`ruleGives`).
    static let sixty = [
        // Equations in x, y and z.
        SystemToSolve(rows: "x+y=3;x-y=1", wanted: "x y"),
        SystemToSolve(rows: "2x+3y=12;x-y=1", wanted: "x y"),
        SystemToSolve(rows: "x+y=s;x-y=d", wanted: "x y"),
        SystemToSolve(rows: "y=2x+1;y=5-x", wanted: "x y"),
        SystemToSolve(rows: "y=mx+c;y=0", wanted: "x y"),
        SystemToSolve(rows: "y=@pow(x;2);y=k", wanted: "x y"),
        SystemToSolve(rows: "y=@pow(x;2);y=2x+3", wanted: "x y"),
        SystemToSolve(rows: "@pow(x;2)+@pow(y;2)=25;y=x+1", wanted: "x y"),
        SystemToSolve(rows: "x+y=3;xy=2", wanted: "x y"),
        SystemToSolve(rows: "ax+by=c;dx+fy=g", wanted: "x y"),
        SystemToSolve(rows: "x+y+z=6;x-y=2", wanted: "x y z"),
        SystemToSolve(rows: "x+y+z=6;x-y=2;y+z=1", wanted: "x y z"),
        SystemToSolve(rows: "x=2;y=x+1", wanted: "x y"),
        SystemToSolve(rows: "x+y=10;x=4y", wanted: "x y"),
        SystemToSolve(rows: "3x=12;x+y=7", wanted: "x y"),
        SystemToSolve(rows: "5=2x+y;1=x-y", wanted: "x y"),
        SystemToSolve(rows: "x=y;y=z;z=1", wanted: "x y z"),
        SystemToSolve(rows: "y=@pow(x;2);x=3", wanted: "x y"),
        SystemToSolve(rows: "x+y+z=a;x+y-z=b;x-y+z=c", wanted: "x y z"),
        SystemToSolve(rows: "x+y=1;x+y=k", wanted: "x y"),
        SystemToSolve(rows: "@sin(x)=@frac(1;2);@cos(y)=0", wanted: "x y"),
        SystemToSolve(rows: "3=x;y=x+2", wanted: "x y"),
        SystemToSolve(rows: "x=1;x=2", wanted: "x"),
        SystemToSolve(rows: "x+y+z+w=10;x-y=2;z=w", wanted: "x y z w", ruleGives: "x y z"),
        // x, y or z among other letters.
        SystemToSolve(rows: "y=2x+c;c=3", wanted: "y c"),
        SystemToSolve(rows: "x+t=5;2x-t=1", wanted: "x t"),
        SystemToSolve(rows: "x=a+b;y=a-b", wanted: "x y"),
        SystemToSolve(rows: "x=r@cos(θ);y=r@sin(θ)", wanted: "x y"),
        SystemToSolve(rows: "s=x+y;d=x-y", wanted: "s d"),
        SystemToSolve(rows: "x+y=s;s=10", wanted: "x y s"),
        SystemToSolve(rows: "x+a=3;y+a=4", wanted: "x y"),
        SystemToSolve(rows: "a@pow(x;2)+bx+c=0;a=1;b=2;c=1", wanted: "x a b c"),
        SystemToSolve(rows: "z=3+4ⅈ;w=@pow(z;2)", wanted: "z w"),
        SystemToSolve(rows: "y=x+1;z=y+1", wanted: "y z"),
        SystemToSolve(rows: "y=x+1;z=y+1;x=1", wanted: "x y z"),
        SystemToSolve(rows: "x=3;a+b=5;a-b=1", wanted: "x a b"),
        SystemToSolve(rows: "x+y=3;x+2y=4", above: "x", wanted: "y"),
        // Other letters alone.
        SystemToSolve(rows: "a+b=10;a-b=2", wanted: "a b"),
        SystemToSolve(rows: "2a+b=5;a=b+1", wanted: "a b"),
        SystemToSolve(rows: "p+q=7;pq=12", wanted: "p q"),
        SystemToSolve(rows: "2l+2w=20;l=3w", wanted: "l w"),
        SystemToSolve(rows: "n+d=20;5n+10d=150", wanted: "n d"),
        SystemToSolve(rows: "a+b+c+d=10;a-b=1;c-d=1;a+c=6", wanted: "a b c d"),
        SystemToSolve(rows: "A=2B;A+B=36", wanted: "A B"),
        SystemToSolve(rows: "C=500+3n;R=8n;C=R", wanted: "C R n"),
        SystemToSolve(rows: "Q=100-2P;Q=10+P", wanted: "Q P"),
        SystemToSolve(rows: "Q=a-bP;Q=c+dP", wanted: "Q P", ruleGives: "Q c"),
        // Formulas, some with their numbers.
        SystemToSolve(rows: "v=u+at;a=2", wanted: "v a"),
        SystemToSolve(rows: "v=u+at;s=ut+@frac(a@pow(t;2);2)", wanted: "v s"),
        SystemToSolve(rows: "F=ma;m=2;a=3", wanted: "F m a"),
        SystemToSolve(rows: "F=ma;F=10;m=2", wanted: "F m a"),
        SystemToSolve(rows: "V=IR;P=VI", wanted: "V P"),
        SystemToSolve(rows: "V=IR;V=12;I=3", wanted: "V I R"),
        SystemToSolve(rows: "A=π@pow(r;2);C=2πr;r=2", wanted: "A C r"),
        SystemToSolve(rows: "C=2πr;C=10", wanted: "C r"),
        SystemToSolve(rows: "T-mg=ma;Mg-T=Ma", wanted: "T a", ruleGives: "T M"),
        SystemToSolve(rows: "T-mg=ma;Mg-T=Ma", above: "g m M", wanted: "T a"),
        SystemToSolve(rows: "x=vt;y=0;y=h-5*@pow(t;2)", wanted: "x y t", ruleGives: "x y h"),
        SystemToSolve(rows: "I+J=K;2I+3K=12;3J+K=5", wanted: "I J K"),
        SystemToSolve(rows: "@frac(1;f)=@frac(1;u)+@frac(1;v);m=@frac(v;u)", above: "f u", wanted: "v m"),
    ]
}
