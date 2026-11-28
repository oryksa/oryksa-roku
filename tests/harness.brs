' Off-device tests of the pure logic of the ORYKSA TV SDK for Roku.
' Run with `npm test` (a community BrightScript interpreter, dev tool only; never on a Roku).
' Prints one line per failed check and a summary line read by tools/run-tests.js.

sub Main()
    m.oryksaTests = {passed: 0, failed: 0, tests: 0, current: ""}
    Tests_Logic()
    Tests_Config()
    Tests_Presenter()
    Tests_Phone()
    Tests_Fake()
    Tests_Demo()
    t = m.oryksaTests
    print "ORYKSA_TESTS tests=" + Str(t.tests).Trim() + " checks_passed=" + Str(t.passed).Trim() + " checks_failed=" + Str(t.failed).Trim()
end sub

sub T_Begin(name as string)
    m.oryksaTests.current = name
    m.oryksaTests.tests = m.oryksaTests.tests + 1
    print "TEST " + name
end sub

sub T_Ok(cond as boolean, what as string)
    if cond then
        m.oryksaTests.passed = m.oryksaTests.passed + 1
    else
        m.oryksaTests.failed = m.oryksaTests.failed + 1
        print "  FAILED: " + what + "  [in: " + m.oryksaTests.current + "]"
    end if
end sub

' A value as text for the comparison and the failure message.
function T_Show(v as dynamic) as string
    t = type(v)
    if t = "roAssociativeArray" or t = "roArray" then return FormatJson(v)
    if t = "String" or t = "roString" then return """" + v + """"
    if t = "Invalid" or t = "roInvalid" or t = "<uninitialized>" then return "invalid"
    if t = "Boolean" or t = "roBoolean" then
        if v then return "true"
        return "false"
    end if
    return Str(v).Trim() + " (" + T_Kind(v) + ")"
end function

function T_Kind(v as dynamic) as string
    t = type(v)
    if t = "roString" then return "String"
    if t = "roInt" or t = "roInteger" or t = "LongInteger" or t = "roLongInteger" then return "Integer"
    if t = "roBoolean" then return "Boolean"
    if t = "roInvalid" or t = "<uninitialized>" then return "Invalid"
    if t = "roFloat" or t = "Double" or t = "roDouble" then return "Float"
    return t
end function

sub T_Eq(actual as dynamic, expected as dynamic, what as string)
    same = T_Kind(actual) = T_Kind(expected) and T_Show(actual) = T_Show(expected)
    if not same then what = what + ": got " + T_Show(actual) + ", expected " + T_Show(expected)
    T_Ok(same, what)
end sub
